package com.asistente.personal

import com.asistente.personal.ui2.DEFAULT_FICHAS
import com.asistente.personal.ui2.Ficha
import com.asistente.personal.ui2.toggleFicha
import org.junit.Assert.assertEquals
import org.junit.Test

/** Elegir las fichas del inicio: como mucho 4, nunca ninguna, y si ya hay 4 sale la más antigua. */
class FichasTest {
    @Test fun byDefaultThereAreFour() = assertEquals(4, DEFAULT_FICHAS.size)

    @Test fun tappingOneThatIsShownTakesItAway() =
        assertEquals(listOf(Ficha.PC, Ficha.GASTOS), toggleFicha(listOf(Ficha.PC, Ficha.MOODLE, Ficha.GASTOS), Ficha.MOODLE))

    @Test fun theLastOneCannotBeRemoved() = assertEquals(listOf(Ficha.GYM), toggleFicha(listOf(Ficha.GYM), Ficha.GYM))

    @Test fun withRoomANewOneGoesAtTheEnd() =
        assertEquals(listOf(Ficha.PC, Ficha.GYM), toggleFicha(listOf(Ficha.PC), Ficha.GYM))

    @Test fun whenFullTheOldestMakesRoom() =
        assertEquals(listOf(Ficha.MOODLE, Ficha.GASTOS, Ficha.ESTUDIO, Ficha.GYM), toggleFicha(DEFAULT_FICHAS, Ficha.GYM))
}
