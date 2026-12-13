package com.asistente.personal.ui3

import androidx.compose.animation.core.Animatable
import androidx.compose.animation.core.animateFloatAsState
import androidx.compose.animation.core.spring
import androidx.compose.foundation.layout.ExperimentalLayoutApi
import androidx.compose.foundation.background
import androidx.compose.foundation.gestures.awaitEachGesture
import androidx.compose.foundation.gestures.awaitFirstDown
import androidx.compose.foundation.gestures.detectVerticalDragGestures
import androidx.compose.foundation.layout.Arrangement
import androidx.compose.foundation.layout.Box
import androidx.compose.foundation.layout.BoxWithConstraints
import androidx.compose.foundation.layout.Column
import androidx.compose.foundation.layout.ColumnScope
import androidx.compose.foundation.layout.FlowRow
import androidx.compose.foundation.layout.Row
import androidx.compose.foundation.layout.Spacer
import androidx.compose.foundation.layout.fillMaxHeight
import androidx.compose.foundation.layout.fillMaxSize
import androidx.compose.foundation.layout.fillMaxWidth
import androidx.compose.foundation.layout.height
import androidx.compose.foundation.layout.padding
import androidx.compose.foundation.layout.safeDrawingPadding
import androidx.compose.foundation.layout.size
import androidx.compose.foundation.layout.width
import androidx.compose.foundation.rememberScrollState
import androidx.compose.foundation.shape.RoundedCornerShape
import androidx.compose.foundation.verticalScroll
import androidx.compose.runtime.Composable
import androidx.compose.runtime.getValue
import androidx.compose.runtime.mutableStateOf
import androidx.compose.runtime.remember
import androidx.compose.runtime.rememberCoroutineScope
import androidx.compose.runtime.setValue
import androidx.compose.ui.Alignment
import androidx.compose.ui.Modifier
import androidx.compose.ui.draw.clip
import androidx.compose.ui.graphics.Brush
import androidx.compose.ui.graphics.Color
import androidx.compose.ui.graphics.graphicsLayer
import androidx.compose.ui.input.pointer.pointerInput
import androidx.compose.ui.platform.LocalDensity
import androidx.compose.ui.platform.testTag
import androidx.compose.ui.semantics.contentDescription
import androidx.compose.ui.semantics.semantics
import androidx.compose.ui.text.font.FontWeight
import androidx.compose.ui.unit.dp
import androidx.compose.ui.unit.sp
import com.asistente.personal.net.DeckAction
import com.asistente.personal.ui.ScreenActions
import com.asistente.personal.ui.ScreenModel
import com.asistente.personal.ui.Text
import com.asistente.personal.ui.instantPress
import com.asistente.personal.ui2.ActionEditor2
import com.asistente.personal.ui2.DayPal
import com.asistente.personal.ui2.Ficha
import com.asistente.personal.ui2.HomeTiles
import com.asistente.personal.ui2.Icon2
import com.asistente.personal.ui2.NightPal
import com.asistente.personal.ui2.ThemeMode
import com.asistente.personal.ui2.VegaDress
import com.asistente.personal.ui2.deckGroups
import com.asistente.personal.ui2.deckLabel
import kotlinx.coroutines.launch

/*
 * «Ajustes» del aspecto «Cristal»: una hoja de iOS que sube desde abajo (y empuja el inicio hacia atrás). A la izquierda,
 * todos los botones del PC como iconos de app, por grupos; a la derecha, los ajustes como en la app Ajustes de iOS: listas
 * agrupadas con interruptores, controles segmentados y flechas.
 */

/**
 * Presenta una hoja de iOS: sube con un muelle, el fondo se oscurece, y se cierra tocando fuera o bajándola con el dedo
 * desde la barrita de arriba.
 */
@Composable
internal fun CristalSheet(visible: Boolean, p: Ios, b: Backdrop, onClose: () -> Unit, content: @Composable ColumnScope.() -> Unit) {
    val t by animateFloatAsState(if (visible) 1f else 0f, if (visible) Springs.snappy() else spring(dampingRatio = 1f, stiffness = 600f), label = "hoja")
    if (!visible && t < 0.002f) return
    val drag = remember { Animatable(0f) }
    val scope = rememberCoroutineScope()
    val closeAt = with(LocalDensity.current) { 90.dp.toPx() }
    BoxWithConstraints(Modifier.fillMaxSize()) {
        val h = constraints.maxHeight.toFloat()
        Box(
            Modifier.fillMaxSize().background(Color.Black.copy(alpha = 0.3f * t)).pointerInput(Unit) {
                awaitEachGesture {
                    awaitFirstDown().consume()
                    onClose()
                }
            },
        )
        Column(
            Modifier.fillMaxSize().padding(top = 12.dp)
                .graphicsLayer { translationY = (1f - t) * h + drag.value }
                .glass(b, RoundedCornerShape(topStart = 30.dp, topEnd = 30.dp), p.glassThick, p.rim)
                // Se traga los toques: no deben llegar al fondo (que cierra la hoja).
                .pointerInput(Unit) { awaitEachGesture { awaitFirstDown(requireUnconsumed = false).consume() } }
                .safeDrawingPadding()
                .testTag("hoja"),
        ) {
            // La barrita para bajarla.
            Box(
                Modifier.fillMaxWidth().height(20.dp).pointerInput(Unit) {
                    detectVerticalDragGestures(
                        onDragEnd = {
                            if (drag.value > closeAt) onClose()
                            scope.launch { drag.animateTo(0f, Springs.snappy()) }
                        },
                    ) { change, dy ->
                        change.consume()
                        scope.launch { drag.snapTo((drag.value + dy).coerceAtLeast(0f)) }
                    }
                },
                contentAlignment = Alignment.Center,
            ) { Box(Modifier.size(38.dp, 5.dp).clip(RoundedCornerShape(50)).background(p.label3)) }
            content()
        }
    }
}

@OptIn(ExperimentalLayoutApi::class)
@Composable
internal fun CristalMore(m: ScreenModel, a: ScreenActions, p: Ios, secondsLeft: Int, canAct: Boolean, onClose: () -> Unit) {
    val ui = m.ui
    var editing by remember { mutableStateOf<DeckAction?>(null) }
    editing?.let { act ->
        ActionEditor2(act, if (p.night) NightPal else DayPal, onDismiss = { editing = null }) { label, color, confirm ->
            a.editAction(act.id, label, color, confirm)
            editing = null
        }
    }
    Row(Modifier.fillMaxWidth().height(40.dp).padding(start = 22.dp, end = 12.dp), verticalAlignment = Alignment.CenterVertically) {
        Text("Ajustes", maxLines = 1, style = T3.title(26.sp, p.label), modifier = Modifier.weight(1f))
        Text(
            "OK", maxLines = 1, style = T3.text(17.sp, p.blue, FontWeight.SemiBold),
            modifier = Modifier.tap(onClick = onClose).padding(horizontal = 10.dp, vertical = 6.dp).semantics { contentDescription = "Cerrar ajustes" },
        )
    }
    Row(Modifier.fillMaxSize().padding(horizontal = 16.dp), horizontalArrangement = Arrangement.spacedBy(16.dp)) {
        // Los botones del PC, por grupos.
        Column(
            Modifier.weight(0.56f).fillMaxHeight().verticalScroll(rememberScrollState()).padding(top = 8.dp, bottom = 16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            deckGroups(ui.actions).forEach { (name, list) ->
                Group(p, name) {
                    list.chunked(5).forEach { row ->
                        Row(Modifier.fillMaxWidth().padding(vertical = 9.dp)) {
                            row.forEach { act ->
                                GridIcon(
                                    p, act, m.icons[act.id], enabled = canAct, confirming = ui.pending?.id == act.id, secondsLeft = secondsLeft,
                                    onClick = { a.press(act.id) }, onEdit = { editing = act }, modifier = Modifier.weight(1f),
                                )
                            }
                            repeat(5 - row.size) { Spacer(Modifier.weight(1f)) }
                        }
                    }
                }
            }
            Text(
                "Mantén pulsado un botón para cambiar su nombre, su color o si pide confirmación. Lo que hace se cambia en el PC.",
                style = T3.text(12.sp, p.label2, line = 16.sp), modifier = Modifier.padding(horizontal = 14.dp),
            )
        }
        // Los ajustes.
        Column(
            Modifier.weight(0.44f).fillMaxHeight().verticalScroll(rememberScrollState()).padding(top = 8.dp, bottom = 16.dp),
            verticalArrangement = Arrangement.spacedBy(14.dp),
        ) {
            Group(p, "Vega") {
                Block(p, "Dónde piensa") {
                    IosSegmented(listOf("En el PC", "En el teléfono"), if (m.brainOnPhone) 1 else 0, p, { a.toggleBrain() }, Modifier.fillMaxWidth())
                    val status = m.brainLabel.removePrefix("IA: ").takeIf { it != "PC" && it != "teléfono" }
                    if (status != null) Text(status, maxLines = 1, style = T3.text(12.sp, p.orange, FontWeight.SemiBold), modifier = Modifier.padding(top = 5.dp))
                }
                ui.voices.firstOrNull { it.id == ui.voice }?.label?.let { SettingRow3(p, "mic", p.pink, "Voz", it, chevron = true, onClick = a.nextVoice) }
                SettingRow3(p, "pad", p.indigo, "Toque", m.touchFeel.label, chevron = true, onClick = a.nextTouchFeel)
                SettingRow3(p, "vega", p.blue, "Accesorios", divider = false) { IosSwitch(VegaDress.on, { VegaDress.on = it }, p, label = "Accesorios") }
            }
            Group(p, "Pantalla") {
                Block(p, "Aspecto") {
                    IosSegmented(listOf("Vega viva", "Cristal"), if (Aspect.cristal) 1 else 0, p, { Aspect.cristal = it == 1 }, Modifier.fillMaxWidth())
                }
                Block(p, "Tema") {
                    IosSegmented(listOf("Auto", "Día", "Noche"), ThemeMode.mode, p, { ThemeMode.mode = it }, Modifier.fillMaxWidth())
                }
                Block(p, "Fichas del inicio · hasta 4", divider = false) {
                    FlowRow(horizontalArrangement = Arrangement.spacedBy(6.dp), verticalArrangement = Arrangement.spacedBy(6.dp)) {
                        Ficha.entries.forEach { f ->
                            val on = f in HomeTiles.list
                            Row(
                                Modifier.height(30.dp).clip(RoundedCornerShape(50)).background(if (on) p.blue else p.fill)
                                    .tap(scaleTo = 0.92f) { HomeTiles.toggle(f) }.padding(horizontal = 12.dp)
                                    .semantics { contentDescription = f.label + if (on) ", puesta" else "" },
                                verticalAlignment = Alignment.CenterVertically,
                            ) {
                                if (on) {
                                    Symbol("check", Color.White, 12.dp)
                                    Spacer(Modifier.width(4.dp))
                                }
                                Text(f.label, maxLines = 1, style = T3.text(13.sp, if (on) Color.White else p.label, FontWeight.Medium))
                            }
                        }
                    }
                }
            }
            val cam = ui.camera
            if (cam.available) {
                Group(p, "Cámara") {
                    Block(p, "Cámara") {
                        IosSegmented(listOf("Frontal", "Trasera"), if (cam.facing == "back") 1 else 0, p, { a.cameraFacing(if (it == 1) "back" else "front") }, Modifier.fillMaxWidth())
                    }
                    val zooms = listOf(1f, 2f, 4f)
                    val zoomAt = zooms.indexOfFirst { it >= cam.zoom - 0.01f }.coerceAtLeast(0)
                    Block(p, "Zoom", divider = cam.facing == "back") {
                        IosSegmented(listOf("1×", "2×", "4×"), zoomAt, p, { a.cameraLook(null, zooms[it]) }, Modifier.fillMaxWidth())
                    }
                    // Solo la cámara trasera tiene linterna.
                    if (cam.facing == "back") {
                        SettingRow3(p, "flame", p.yellow, "Linterna", divider = false) { IosSwitch(cam.torch, { a.cameraLook(it, null) }, p, label = "Linterna") }
                    }
                }
            }
            Group(p, null) {
                SettingRow3(p, "gear", p.gray, "Ajustes de Android", chevron = true, divider = false, onClick = a.openAndroid)
            }
        }
    }
}

/** Un bloque de una lista agrupada con su título pequeño encima y un control debajo (un segmentado, unas fichas…). */
@Composable
private fun Block(p: Ios, title: String, divider: Boolean = true, content: @Composable ColumnScope.() -> Unit) {
    Column(Modifier.fillMaxWidth().padding(start = 12.dp, end = 12.dp, top = 10.dp)) {
        Text(title, maxLines = 1, style = T3.text(13.sp, p.label2, FontWeight.Medium), modifier = Modifier.padding(bottom = 6.dp))
        content()
        Spacer(Modifier.height(10.dp))
        if (divider) Box(Modifier.fillMaxWidth().height(1.dp).background(p.separator))
    }
}

/** Un botón del PC en la rejilla: su icono de app y su nombre. Mantenerlo pulsado lo edita. */
@Composable
private fun GridIcon(
    p: Ios, act: DeckAction, bitmap: androidx.compose.ui.graphics.ImageBitmap?, enabled: Boolean, confirming: Boolean, secondsLeft: Int,
    onClick: () -> Unit, onEdit: () -> Unit, modifier: Modifier,
) {
    val pressed = remember { mutableStateOf(false) }
    val s by animateFloatAsState(if (pressed.value) 0.86f else 1f, Springs.snappy(), label = "icono")
    Column(
        modifier.graphicsLayer { alpha = if (enabled || confirming) 1f else 0.4f }
            .instantPress(enabled = enabled, pressed = pressed, onPress = onClick, onLongPress = onEdit),
        horizontalAlignment = Alignment.CenterHorizontally,
    ) {
        Box(
            Modifier.graphicsLayer {
                scaleX = s
                scaleY = s
            },
        ) {
            if (confirming) {
                Box(
                    Modifier.size(46.dp).clip(Squircle(46.dp * 0.225f)).background(Brush.verticalGradient(listOf(p.red.lighter(), p.red))),
                    contentAlignment = Alignment.Center,
                ) { Text("$secondsLeft", maxLines = 1, style = T3.title(22.sp, Color.White)) }
            } else {
                AppIcon(act.icon, bitmap, p.tone(act.color), 46.dp)
            }
            if (pressed.value) Box(Modifier.size(46.dp).clip(Squircle(46.dp * 0.225f)).background(Color.Black.copy(alpha = 0.2f)))
        }
        Spacer(Modifier.height(5.dp))
        Text(
            if (confirming) "¿Seguro?" else deckLabel(act.label), maxLines = 1,
            style = T3.text(11.sp, if (confirming) p.red else p.label, if (confirming) FontWeight.Bold else FontWeight.Medium),
        )
    }
}
