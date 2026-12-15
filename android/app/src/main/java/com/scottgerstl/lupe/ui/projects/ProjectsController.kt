package com.scottgerstl.lupe.ui.projects

import androidx.compose.runtime.Stable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.setValue
import com.scottgerstl.lupe.core.LupeCore
import com.scottgerstl.lupe.core.PhoneHome
import com.scottgerstl.lupe.core.PhoneProject
import com.scottgerstl.lupe.core.PhoneProjectStore
import com.scottgerstl.lupe.core.PlayingNow
import com.scottgerstl.lupe.core.PlayingSource
import com.scottgerstl.lupe.core.ProjectTransfer
import com.scottgerstl.lupe.core.ProjectsState
import com.scottgerstl.lupe.core.TransferDefaults
import com.scottgerstl.lupe.core.TransferEvent
import com.scottgerstl.lupe.core.playingNow
import com.scottgerstl.lupe.core.skiffName
import com.scottgerstl.lupe.core.transfer
import com.scottgerstl.lupe.core.transferWords
import com.scottgerstl.lupe.ui.shell.MessageKind
import com.scottgerstl.lupe.ui.shell.MessageModel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.flow.first
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull
import kotlinx.serialization.json.JsonElement

/** What a phone-project job is doing: the words, and how far a write has got (null: no measure). */
data class ProjectsBusy(val label: String, val progress: Float? = null)

/**
 * The phone's projects and the jobs that move music between them and the FM-1 (Scott, 2026-11-17), as the iPad's ProjectStore does them:
 * Save to this phone, Save over a phone project, Open one (keeping a safety copy of unsaved work first), and Copy a slot to this phone. Every
 * result and refusal goes to the app strip (the [MessageModel] [attach]ed); progress shows in the sheet's Playing now row ([busy]).
 *
 * [scope] must outlive the window (QA 2026-12-15): the Activity is rebuilt when the phone sleeps or wakes, and a job run in the sheet's
 * composition was cancelled half way (P2 loaded, P1 never put back). [ProjectsJobs] holds one per core on a process-wide scope; a message
 * posted while no window is attached waits for the next one.
 */
@Stable
class ProjectsController(
    private val core: LupeCore,
    private val store: PhoneProjectStore,
    private val scope: CoroutineScope,
    messages: MessageModel? = null,
) {
    private var sink: MessageModel? = messages
    /** Messages posted while no window's strip was attached (the window being rebuilt), in order, for the next one. */
    private val held = mutableListOf<Pair<MessageKind, String>>()

    /** The window's strip: messages go there from now on, the ones held first. */
    fun attach(m: MessageModel) { sink = m; held.forEach { (k, t) -> m.post(k, t) }; held.clear() }
    /** The window that attached [m] is gone (unless another has attached since). */
    fun detach(m: MessageModel) { if (sink === m) sink = null }

    var busy by mutableStateOf<ProjectsBusy?>(null); private set
    var files by mutableStateOf(store.projects); private set
    var safetyCopies by mutableStateOf(store.safetyCopies); private set
    private var home by mutableStateOf(store.home)

    fun nextName(): String = store.nextName()

    /** The playing music, from the core's projects area and the phone's own record of where it lives. */
    fun playing(state: ProjectsState): PlayingNow = playingNow(state, home) { id -> files.firstOrNull { it.id == id }?.name }

    /** A load or save on an FM-1 slot was asked for: the music lives there now, not in a phone file. */
    fun leftPhone() { moveHome(null) }

    // ---- jobs

    /** What the FM-1 holds, into a new phone project named [name]; the music lives in that file from now on. */
    fun saveToPhone(name: String) = job("Saving to this phone…") {
        val e = read() ?: return@job fail("save to this phone")
        val p = io { store.save(name, e.skiff!!, e.fingerprint.orEmpty()) }
        rememberHome(p.id)
        confirm("Saved ${p.name} on this phone.")
    }

    /** Save on a phone project: the FM-1's music over that file. */
    fun saveOver(projectId: String) {
        val name = files.firstOrNull { it.id == projectId }?.name ?: return
        job("Saving $name…") {
            val e = read() ?: return@job fail("save $name")
            io { store.overwrite(projectId, e.skiff!!, e.fingerprint.orEmpty()) }
            rememberHome(projectId)
            confirm("Saved $name on this phone.")
        }
    }

    /**
     * A phone project onto the FM-1 as the music. Over unsaved work, a safety copy is kept first (the iPad's rule). A safety copy goes on
     * unnamed and isn't anyone's home.
     */
    fun open(p: PhoneProject) = job("Opening ${p.name}…", 0f, writes = "open ${p.name}") {
        if (playing(core.projects.value).needsSaving) {
            step("Keeping a safety copy…")
            read()?.let { e -> io { store.keepSafetyCopy("Before opening ${p.name}", e.skiff!!, e.fingerprint.orEmpty()) } }
                ?: return@job fail("keep a safety copy before opening ${p.name}")
        }
        step("Opening ${p.name}…", 0f)
        val name = if (p.isSafetyCopy) "" else p.name
        ifCancelled = "${p.name} may be only partly on the FM-1. Open it again."
        val e = write(p.skiff, name)
        if (!e.ok) return@job refuse(transferWords(e, "open ${p.name}"))
        if (p.isSafetyCopy) moveHome(null) else rememberHome(p.id, skiffName(name))
        confirm("Opened ${p.name} on the FM-1.")
    }

    /**
     * A fresh start (Scott, 2026-11-23): a blank project as the music, as the FM-1's SAVE › PROJECT NEW. Changes since the last save are kept
     * as a safety copy first, as opening does; no slot changes, so the slot it came from stays as last saved.
     */
    fun newProject() = job("Starting a new project…", 0f, writes = "start a new project") {
        if (playing(core.projects.value).needsSaving) {
            step("Keeping a safety copy…")
            read()?.let { e -> io { store.keepSafetyCopy("Before a new project", e.skiff!!, e.fingerprint.orEmpty()) } }
                ?: return@job fail("keep a safety copy before starting a new project")
        }
        step("Starting a new project…", 0f)
        ifCancelled = "The FM-1 may hold a partly blank project. Start a new project again, or open a safety copy."
        val e = writeOp(ProjectTransfer(TransferDefaults.nextId(), "new"))
        if (!e.ok) return@job refuse(transferWords(e, "start a new project"))
        moveHome(null)
        confirm("Started a new project. Save it to keep it.")
    }

    /**
     * FM-1 slot [slot] (0…3) copied into a phone project named after it. The playing music is kept first (to its home when it changed, or as a
     * safety copy when it has none: the same rule as opening), the slot is loaded and read, and then what was playing goes back.
     */
    fun copyToPhone(slot: Int) = copyToPhone(slot, thenDelete = false)

    /**
     * Move: [copyToPhone], then (only once the copy is saved on the phone) slot [slot] emptied on the FM-1 (Scott, 2026-11-22: "clear one of the
     * projects from the fm1 and offload it to the phone"). Needs [ProjectsState.canDelete].
     */
    fun moveToPhone(slot: Int) = copyToPhone(slot, thenDelete = true)

    /** FM-1 slot [slot] (0…3) emptied (Skiff-Lupe v8). The music playing stays; patterns only the slot used stay in the pool, unused. */
    fun deleteSlot(slot: Int) {
        val st = core.projects.value
        val tag = "P${slot + 1}"
        val name = st.slots.firstOrNull { it.slot == slot }?.name.orEmpty()
        job("Deleting $tag…", writes = "delete $tag") {
            val e = run(ProjectTransfer(TransferDefaults.nextId(), "deleteSlot", slot = slot))
            if (e.ok) confirm(if (name.isEmpty()) "Deleted $tag from the FM-1." else "Deleted $tag $name from the FM-1.")
            else refuse(transferWords(e, "delete $tag"))
        }
    }

    private fun copyToPhone(slot: Int, thenDelete: Boolean) {
        val st = core.projects.value
        val slotName = st.slots.firstOrNull { it.slot == slot }?.name.orEmpty().ifEmpty { "P${slot + 1}" }
        val p = playing(st)
        val tag = "P${slot + 1}"
        // the slot is the music already, unchanged: Copy only reads (allowed while read-only); anything else loads a slot or writes
        val itIsTheMusic = p.source == PlayingSource.Slot && p.slot == slot && !p.changed
        job("${if (thenDelete) "Moving" else "Copying"} $tag to this phone…", writes = if (thenDelete || !itIsTheMusic) "${if (thenDelete) "move" else "copy"} $tag" else null) {
            // 1. what's playing, kept, and how to put it back
            var restore: (suspend () -> TransferEvent)? = null
            var keptWhere = ""
            when (p.source) {
                PlayingSource.Phone -> {
                    val id = p.projectId!!
                    if (p.changed) {
                        // its changes: a safety copy, written back after under its name (as iOS), the file left as saved
                        step("Keeping a safety copy…")
                        val e = read() ?: return@job fail("keep a safety copy before copying $tag")
                        val copy = io { store.keepSafetyCopy("Before copying $tag", e.skiff!!, e.fingerprint.orEmpty()) }
                        keptWhere = "as a safety copy on this phone"
                        restore = { write(copy.skiff, p.name, edited = true).also { r -> if (r.ok) rememberHome(id, skiffName(p.name)) } }
                    } else keptWhere = "on this phone"
                    if (restore == null) restore = {
                        val f = store.get(id)
                        if (f == null) TransferEvent(0, "failed", error = "refused")
                        else write(f.skiff, f.name).also { r -> if (r.ok) rememberHome(id, skiffName(f.name)) }
                    }
                }
                PlayingSource.Slot -> {
                    val home = p.slot!!
                    moveHome(null)
                    if (p.changed) {
                        // changed since its slot: a safety copy, written back after (as iOS), never saved over the slot unasked
                        step("Keeping a safety copy…")
                        val e = read() ?: return@job fail("keep a safety copy before copying $tag")
                        val copy = io { store.keepSafetyCopy("Before copying $tag", e.skiff!!, e.fingerprint.orEmpty()) }
                        keptWhere = "as a safety copy on this phone"
                        restore = { write(copy.skiff, st.name, edited = true) }
                    } else if (home != slot) {
                        keptWhere = "in P${home + 1}"
                        restore = { run(ProjectTransfer(TransferDefaults.nextId(), "loadSlot", slot = home)) }
                    }
                }
                PlayingSource.New -> {
                    step("Keeping a safety copy…")
                    val e = read() ?: return@job fail("keep a safety copy before copying $tag")
                    val copy = io { store.keepSafetyCopy("Before copying $tag", e.skiff!!, e.fingerprint.orEmpty()) }
                    keptWhere = "as a safety copy on this phone"
                    restore = { write(copy.skiff, "", edited = true).also { r -> if (r.ok) moveHome(null) } }
                }
            }
            // 2. the slot becomes the music
            if (!itIsTheMusic) {
                step("Loading $tag…")
                ifCancelled = "$tag may be playing now instead of ${p.name}" + (if (keptWhere.isNotEmpty()) "; ${p.name} is kept $keptWhere." else ".")
                val e = run(ProjectTransfer(TransferDefaults.nextId(), "loadSlot", slot = slot))
                if (!e.ok) return@job refuse(transferWords(e, "load $tag") + if (keptWhere.isNotEmpty() && p.changed) " ${p.name} is kept $keptWhere." else "")
            }
            // 3. read it into a phone project
            step("Copying $tag to this phone…")
            val got = read()
            val saved = got?.let { e -> io { store.save(store.uniqueName(slotName), e.skiff!!, e.fingerprint.orEmpty()) } }
            // 4. put back what was playing, whatever happened in 3
            val back = restore?.let { r -> step("Putting back ${p.name}…", 0f); r() }
            ifCancelled = null
            when {
                saved == null && back?.ok != false -> refuse("Couldn't copy $tag: the FM-1 didn't send it. ${if (back != null) "${p.name} is back on the FM-1. " else ""}Try again.")
                saved == null -> refuse("Couldn't copy $tag, and ${p.name} didn't go back on the FM-1. $tag is playing now; ${p.name} is kept $keptWhere.")
                back?.ok == false -> refuse("Copied $tag to this phone as ${saved.name}, but ${p.name} didn't go back on the FM-1. " +
                    "$tag is playing now; ${p.name} is kept $keptWhere${if (back.error == "poolFull") " (not enough free pattern numbers)" else ""}.")
                !thenDelete -> {
                    // the playing slot itself, copied: the phone copy is its home now, so nothing asks for a safety copy of it later
                    if (restore == null && p.source == PlayingSource.Slot) rememberHome(saved.id)
                    confirm("Copied $tag to this phone as ${saved.name}.")
                }
                else -> {
                    // 5. (Move) the copy is safe on the phone: the slot emptied
                    step("Emptying $tag…")
                    val d = run(ProjectTransfer(TransferDefaults.nextId(), "deleteSlot", slot = slot))
                    if (d.ok) {
                        // the playing slot, moved: the music stays (on no slot now), and the phone copy is its home (QA 2026-12-15: it was
                        // "New, not saved anywhere", so the next Open or New kept a needless safety copy)
                        if (restore == null && p.source == PlayingSource.Slot) {
                            withTimeoutOrNull(2000) { core.projects.first { s -> s.slots.none { it.slot == slot && it.current } } }
                            rememberHome(saved.id)
                        }
                        confirm("Moved $tag to this phone as ${saved.name}. $tag is empty now.")
                    }
                    else refuse("Copied $tag to this phone as ${saved.name}, but ${transferWords(d, "empty $tag").replaceFirstChar { it.lowercase() }}")
                }
            }
        }
    }

    // ---- managing (no FM-1 needed)

    fun rename(id: String, name: String) { scope.launch { if (!io { store.rename(id, name) }) refuse("Couldn't rename it. Type a name, then try again."); reload() } }
    fun duplicate(id: String) { scope.launch { io { store.duplicate(id) }?.let { confirm("Made ${it.name}.") }; reload() } }
    fun delete(id: String) { scope.launch { io { store.delete(id) }; reload() } }

    // ---- plumbing

    /**
     * Runs [body] as the one project job. [writes]: what it does in words ("start a new project") when it writes to the FM-1, so a read-only
     * Lupe refuses it here, before it stops the FM-1 or keeps a safety copy (QA 2026-12-15); null for a job that only reads.
     */
    private fun job(label: String, progress: Float? = null, writes: String? = null, body: suspend () -> Unit) {
        if (busy != null) return refuse("A project job is still going. Wait for it to finish.")
        val st = core.projects.value
        if (st.busy) return refuse("A project load or save is still going on the FM-1. Wait for it to finish.")
        if (writes != null && st.readOnly) return refuse(transferWords(TransferEvent(0, "failed", error = "readOnly"), writes))
        busy = ProjectsBusy(label, progress)
        ifCancelled = null
        scope.launch {
            try { body() }
            catch (c: CancellationException) {
                // the app's scope ended mid-job (it shouldn't: ProjectsJobs' outlives every window): say where the FM-1 was left
                val where = ifCancelled
                withContext(NonCancellable) { refuse("Lupe stopped before it finished: ${label.removeSuffix("…").replaceFirstChar { it.lowercase() }}. " + (where ?: "Check the FM-1 before you go on.")) }
                throw c
            }
            finally { busy = null; ifCancelled = null; withContext(NonCancellable) { reload() } }
        }
    }

    /** What the FM-1 holds if the job stops now, in words, for the refusal a cancelled job posts; null: nothing on the FM-1 is half done. */
    private var ifCancelled: String? = null

    private fun step(label: String, progress: Float? = null) { busy = ProjectsBusy(label, progress) }

    private var lastFailure: TransferEvent? = null

    /** The FM-1's music and patterns; null when it failed (kept in [lastFailure] for [fail]). */
    private suspend fun read(): TransferEvent? {
        val e = core.transfer(ProjectTransfer(TransferDefaults.nextId(), "read"))
        return if (e.ok && e.skiff != null) e else { lastFailure = e; null }
    }

    private suspend fun write(skiff: JsonElement, name: String, edited: Boolean = false): TransferEvent =
        core.transfer(ProjectTransfer(TransferDefaults.nextId(), "write", skiff = skiff, name = name, edited = edited.takeIf { it }), timeoutMs = 300_000) { v ->
            busy = busy?.copy(progress = v.toFloat())
        }

    private suspend fun run(op: ProjectTransfer): TransferEvent = core.transfer(op)

    /** A transfer that writes the music ("new"): a write's time and its progress in Playing now. */
    private suspend fun writeOp(op: ProjectTransfer): TransferEvent =
        core.transfer(op, timeoutMs = 300_000) { v -> busy = busy?.copy(progress = v.toFloat()) }

    private fun fail(what: String) =
        refuse(transferWords(lastFailure ?: TransferEvent(0, "failed", error = "noAnswer"), what))

    private fun refuse(text: String) = say(MessageKind.Refusal, text)
    private fun confirm(text: String) = say(MessageKind.Confirmation, text)
    private fun say(kind: MessageKind, text: String) { sink?.post(kind, text) ?: held.add(kind to text) }

    /** The music lives in phone file [id] now: remembered with the name the FM-1 shows and its current slot, once the core has published them. */
    private suspend fun rememberHome(id: String, fm1Name: String? = null) {
        val st = if (fm1Name == null) core.projects.value
            else withTimeoutOrNull(2000) { core.projects.first { it.name == fm1Name } } ?: core.projects.value
        moveHome(PhoneHome(id, st.name, st.slots.firstOrNull { it.current }?.slot))
    }

    private fun moveHome(h: PhoneHome?) { store.home = h; home = h }

    private suspend fun reload() { io { store.load() }; files = store.projects; safetyCopies = store.safetyCopies; home = store.home }

    private suspend fun <T> io(body: () -> T): T = withContext(Dispatchers.IO) { body() }
}

/**
 * The phone-project jobs, one [ProjectsController] per core, on a scope that lives as long as the app's process (QA 2026-12-15): the window is
 * rebuilt on sleep and wake, and a Copy, Move, Open or New must finish, or the FM-1 is left half way. The Projects sheet takes its controller
 * from here and attaches the window's message strip to it.
 */
object ProjectsJobs {
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)
    private val byCore = mutableMapOf<LupeCore, ProjectsController>()

    /** [core]'s controller; made with [store] the first time. Idle ones of other cores (a demo left) are let go. */
    fun of(core: LupeCore, store: () -> PhoneProjectStore): ProjectsController {
        byCore.entries.removeAll { (c, p) -> c !== core && p.busy == null }
        return byCore.getOrPut(core) { ProjectsController(core, store(), scope) }
    }
}
