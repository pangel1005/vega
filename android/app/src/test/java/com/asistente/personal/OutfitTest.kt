package com.asistente.personal

import com.asistente.personal.ui2.Outfit
import com.asistente.personal.ui2.outfitFor
import org.junit.Assert.assertEquals
import org.junit.Test

/** Lo que se pone Vega en el inicio: el juego manda sobre el estudio, y el estudio sobre la música. */
class OutfitTest {
    @Test fun nothingGoingOnMeansNoOutfit() = assertEquals(Outfit.NONE, outfitFor(gaming = false, studying = false, playing = false))
    @Test fun musicMeansHeadphones() = assertEquals(Outfit.HEADPHONES, outfitFor(gaming = false, studying = false, playing = true))
    @Test fun studyWinsOverMusic() = assertEquals(Outfit.GLASSES, outfitFor(gaming = false, studying = true, playing = true))
    @Test fun gameWinsOverEverything() = assertEquals(Outfit.HEADSET, outfitFor(gaming = true, studying = true, playing = true))
}
