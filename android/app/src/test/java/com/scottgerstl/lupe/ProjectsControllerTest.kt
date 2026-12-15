package com.scottgerstl.lupe

import com.scottgerstl.lupe.core.FakeLupeCore
import com.scottgerstl.lupe.core.PhoneProjectStore
import com.scottgerstl.lupe.core.PlayingNow
import com.scottgerstl.lupe.core.PlayingSource
import com.scottgerstl.lupe.core.ProjectSlot
import com.scottgerstl.lupe.core.ProjectsState
import com.scottgerstl.lupe.ui.projects.ProjectSlotUi
import com.scottgerstl.lupe.ui.projects.ProjectsController
import com.scottgerstl.lupe.ui.projects.deleteWords
import com.scottgerstl.lupe.ui.projects.newWords
import com.scottgerstl.lupe.ui.shell.MessageKind
import com.scottgerstl.lupe.ui.shell.MessageModel
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import org.junit.After
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Rule
import org.junit.Test
import org.junit.rules.TemporaryFolder

/**
 * The Projects sheet's jobs on the fake core (QA 2026-12-15): New leaves the music new, read-only refuses before anything happens, a Move of
 * the playing slot makes the phone copy its home, and a job's message waits for a window when none is attached.
 */
class ProjectsControllerTest {
    @get:Rule val tmp = TemporaryFolder()
    private val scope = CoroutineScope(SupervisorJob() + Dispatchers.Default)
    @After fun end() = scope.cancel()

    private val p1Playing = ProjectsState(
        slots = listOf(ProjectSlot(0, true, "NIGHT DRIVE", current = true), ProjectSlot(1, true, "KOTO"), ProjectSlot(2), ProjectSlot(3)),
        name = "NIGHT DRIVE", changed = false, canDelete = true,
    )

    private fun setUp(state: ProjectsState, messages: MessageModel? = MessageModel()): Triple<FakeLupeCore, ProjectsController, PhoneProjectStore> {
        val core = FakeLupeCore(scope, emptyMap(), "searching")
        core.setProjects(state)
        val store = PhoneProjectStore(tmp.root)
        return Triple(core, ProjectsController(core, store, scope, messages), store)
    }

    private fun waitIdle(c: ProjectsController) {
        val end = System.currentTimeMillis() + 10_000
        Thread.sleep(50)
        while (c.busy != null && System.currentTimeMillis() < end) Thread.sleep(20)
        Thread.sleep(100)          // the reload after the job
        assertNull("the job finished", c.busy)
    }

    @Test fun newLeavesTheMusicNewAndOnNoSlot() {
        val m = MessageModel()
        val (core, c, store) = setUp(p1Playing, m)
        c.newProject()
        waitIdle(c)
        val now = c.playing(core.projects.value)
        assertEquals(PlayingSource.New, now.source)
        assertTrue(core.projects.value.slots.none { it.current })
        assertEquals(MessageKind.Confirmation, m.current?.kind)
        assertTrue(store.safetyCopies.isEmpty())            // P1 was saved and unchanged: nothing to keep
    }

    @Test fun readOnlyRefusesNewAndOpenBeforeAnything() {
        val m = MessageModel()
        val (_, c, store) = setUp(p1Playing.copy(changed = true, readOnly = true), m)
        c.newProject()
        assertNull("no job started", c.busy)
        assertEquals(MessageKind.Refusal, m.current?.kind)
        assertTrue(m.current!!.text, m.current!!.text.startsWith("Couldn't start a new project: Lupe is read-only"))
        val f = store.save("Koto", kotlinx.serialization.json.JsonObject(emptyMap()), "")
        c.open(f)
        assertNull(c.busy)
        assertTrue(m.current!!.text.startsWith("Couldn't open Koto: Lupe is read-only"))
        Thread.sleep(400)
        assertTrue("no safety copy was kept", store.safetyCopies.isEmpty())
    }

    @Test fun readOnlyStillCopiesThePlayingSlotUnchanged() {
        // Copy of the slot that is the music, unchanged, only reads: allowed while read-only
        val m = MessageModel()
        val (_, c, store) = setUp(p1Playing.copy(readOnly = true), m)
        c.copyToPhone(0)
        waitIdle(c)
        assertEquals(listOf("NIGHT DRIVE"), store.projects.map { it.name })
        assertEquals(MessageKind.Confirmation, m.current?.kind)
    }

    @Test fun moveOfThePlayingSlotMakesThePhoneCopyItsHome() {
        val m = MessageModel()
        val (core, c, store) = setUp(p1Playing, m)
        c.moveToPhone(0)
        waitIdle(c)
        val saved = store.projects.single()
        val st = core.projects.value
        assertFalse(st.slots[0].used)
        val now: PlayingNow = c.playing(st)
        assertEquals(PlayingSource.Phone, now.source)
        assertEquals(saved.id, now.projectId)
        assertFalse("no needless safety copy next time", now.needsSaving)
        assertTrue(m.current!!.text, m.current!!.text.startsWith("Moved P1 to this phone"))
    }

    @Test fun deleteSlotEmptiesItAndSaysSo() {
        val m = MessageModel()
        val (core, c, _) = setUp(p1Playing, m)
        c.deleteSlot(1)
        waitIdle(c)
        assertFalse(core.projects.value.slots[1].used)
        assertEquals("Deleted P2 KOTO from the FM-1.", m.current?.text)
    }

    @Test fun aJobsMessageWaitsForAWindow() {
        // the window rebuilt (sleep, wake) while the job ran: the message goes to the next strip attached
        val (_, c, _) = setUp(p1Playing, messages = null)
        c.deleteSlot(1)
        waitIdle(c)
        val m = MessageModel()
        c.attach(m)
        assertEquals("Deleted P2 KOTO from the FM-1.", m.current?.text)
        // a strip let go isn't posted to
        c.detach(m)
        val gone = m.current
        c.deleteSlot(0)
        waitIdle(c)
        assertEquals(gone, m.current)
        val next = MessageModel()
        c.attach(next)
        assertEquals("Deleted P1 NIGHT DRIVE from the FM-1.", next.current?.text)
    }

    @Test fun wordsForNewAndDelete() {
        assertTrue(newWords(PlayingNow("UNTITLED", PlayingSource.New, false)).contains("isn't saved anywhere"))
        assertFalse(newWords(PlayingNow("UNTITLED", PlayingSource.New, false)).contains("last save"))
        assertTrue(newWords(PlayingNow("KOTO", PlayingSource.Slot, true, slot = 1)).contains("KOTO's changes since its last save"))
        assertTrue(deleteWords(ProjectSlotUi(2, "KOTO", "")).endsWith("The FM-1 stops."))
    }
}
