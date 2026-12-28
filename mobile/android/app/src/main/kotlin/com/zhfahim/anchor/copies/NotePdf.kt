package com.zhfahim.anchor.copies

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.ImageDecoder
import android.graphics.Paint
import android.graphics.Path
import android.graphics.RectF
import android.graphics.Typeface
import android.graphics.pdf.PdfDocument
import android.os.Build
import android.text.Layout
import android.text.SpannableStringBuilder
import android.text.Spanned
import android.text.StaticLayout
import android.text.TextPaint
import android.text.style.BackgroundColorSpan
import android.text.style.StrikethroughSpan
import android.text.style.StyleSpan
import android.text.style.TypefaceSpan
import android.text.style.UnderlineSpan
import java.io.Closeable
import java.io.File
import java.io.OutputStream
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

/** Lays a note out on A4 pages, in points, black on white, in [face]. */
class NotePdf(private val face: Typeface, private val scale: Float) : Closeable {

    private val document = PdfDocument()
    private var page: PdfDocument.Page? = null
    private var pageCount = 0
    private var y = MARGIN

    private val canvas: Canvas
        get() = (page ?: startPage()).canvas

    private fun startPage(): PdfDocument.Page {
        page?.let(document::finishPage)
        val info = PdfDocument.PageInfo.Builder(PAGE_WIDTH, PAGE_HEIGHT, ++pageCount).create()
        y = MARGIN
        return document.startPage(info).also { page = it }
    }

    fun writeTo(stream: OutputStream) {
        (page ?: startPage()).let(document::finishPage)
        page = null
        document.writeTo(stream)
    }

    override fun close() {
        page?.let(document::finishPage)
        page = null
        document.close()
    }

    fun title(text: String) {
        if (text.isEmpty()) return
        write(text, paint(22f, isBold = true), LEFT, WIDTH)
        y += 10f
    }

    fun add(block: Map<String, Any?>) {
        val type = block["type"] as? String
        val level = (block["level"] as? Number)?.toInt() ?: 0
        if (type == "picture") {
            return picture(File(block["path"] as String), level, (block["width"] as Number).toFloat())
        }
        val runs = (block["runs"] as? List<*>).orEmpty().filterIsInstance<Map<*, *>>()
        val text = styled(runs)
        val start = LEFT + level * INDENT
        when (type) {
            "h1" -> heading(text, 19f)
            "h2" -> heading(text, 16f)
            "h3" -> heading(text, 13.5f)
            "quote" -> write(text, paint(BODY, MUTED), LEFT + 14f, WIDTH - 14f) { top, bottom, _ ->
                canvas.drawRect(LEFT, top, LEFT + 2.5f, bottom, fill(LINE))
            }
            "code" -> {
                val code = paint(10f).apply { typeface = Typeface.MONOSPACE }
                write(text, code, LEFT + 8f, WIDTH - 16f, gap = 0f) { top, bottom, _ ->
                    canvas.drawRect(LEFT, top, LEFT + WIDTH, bottom, fill(CODE))
                }
            }
            "bullet", "ordered", "check" -> {
                val isDone = block["done"] == true
                val paint = paint(BODY, if (isDone) MUTED else INK)
                if (isDone) text.setSpan(StrikethroughSpan(), 0, text.length, Spanned.SPAN_INCLUSIVE_INCLUSIVE)
                write(text, paint, start + MARKER, WIDTH - level * INDENT - MARKER, gap = 3f) { top, _, isFirst ->
                    if (isFirst) marker(type, block["marker"] as? String, isDone, level, start, top, paint)
                }
            }
            else -> write(text, paint(BODY), LEFT, WIDTH, gap = 4f)
        }
    }

    private fun heading(text: CharSequence, size: Float) {
        val paint = paint(size, isBold = true)
        if (y > MARGIN) y += size * 0.5f
        // Not alone at the bottom of a page.
        if (y + size * 1.4f + BODY * 3 > BOTTOM) startPage()
        write(text, paint, LEFT, WIDTH, gap = 4f)
    }

    /** Writes [text], going on to the next page where this one is full. */
    private fun write(
        text: CharSequence,
        paint: TextPaint,
        x: Float,
        width: Float,
        gap: Float = 4f,
        /** Draws behind the lines of each page, or beside them: top, bottom, whether it is the first. */
        decorate: ((Float, Float, Boolean) -> Unit)? = null,
    ) {
        if (page == null) startPage()
        var rest = text
        var isFirst = true
        while (true) {
            val layout = layout(rest, paint, width)
            var lines = 0
            while (lines < layout.lineCount && y + layout.getLineBottom(lines) <= BOTTOM) lines++
            if (lines == 0) {
                // A line that no page has room for still has to go somewhere.
                if (y > MARGIN) {
                    startPage()
                    continue
                }
                lines = 1
            }
            val isLast = lines == layout.lineCount
            val shown = if (isLast) layout else layout(rest.subSequence(0, layout.getLineEnd(lines - 1)), paint, width)
            val height = layout.getLineBottom(lines - 1).toFloat()
            decorate?.invoke(y, y + height, isFirst)
            canvas.save()
            canvas.translate(x, y)
            shown.draw(canvas)
            canvas.restore()
            y += height
            if (isLast) break
            rest = rest.subSequence(layout.getLineEnd(lines - 1), rest.length)
            isFirst = false
            startPage()
        }
        y += gap
    }

    private fun marker(
        type: String,
        number: String?,
        isDone: Boolean,
        level: Int,
        x: Float,
        top: Float,
        paint: TextPaint,
    ) {
        val baseline = top - paint.fontMetrics.top
        // Halfway up the capitals.
        val middle = baseline - paint.textSize * 0.35f
        when (type) {
            "ordered" -> {
                val text = paint(BODY, MUTED).apply { textAlign = Paint.Align.RIGHT }
                canvas.drawText(number.orEmpty(), x + MARKER - 5f, baseline, text)
            }
            "bullet" -> {
                val dot = if (level % 2 == 0) fill(INK) else stroke(INK, 0.9f)
                canvas.drawCircle(x + 9f, middle, 2.1f, dot)
            }
            else -> {
                val box = RectF(x + 3f, middle - 5f, x + 13f, middle + 5f)
                canvas.drawRoundRect(box, 2.5f, 2.5f, if (isDone) fill(MUTED) else stroke(MUTED, 1f))
                if (isDone) {
                    val tick = Path().apply {
                        moveTo(box.left + 2.4f, middle + 0.2f)
                        lineTo(box.left + 4.3f, middle + 2.2f)
                        lineTo(box.left + 7.7f, middle - 2f)
                    }
                    canvas.drawPath(tick, stroke(Color.WHITE, 1.3f))
                }
            }
        }
    }

    private fun picture(file: File, level: Int, share: Float) {
        val room = (WIDTH - level * INDENT) * share
        val bitmap = decode(file, (room * PIXELS_PER_POINT).roundToInt()) ?: return
        try {
            // Small ones aren't stretched past 72 pixels an inch.
            var width = min(room, bitmap.width.toFloat())
            var height = width * bitmap.height / bitmap.width
            val highest = (BOTTOM - MARGIN) * 0.9f
            if (height > highest) {
                width *= highest / height
                height = highest
            }
            if (page == null) startPage()
            if (y + 4f + height > BOTTOM && y > MARGIN) startPage()
            val left = LEFT + level * INDENT
            y += 4f
            canvas.drawBitmap(bitmap, null, RectF(left, y, left + width, y + height), Paint(Paint.FILTER_BITMAP_FLAG))
            y += height + 8f
        } finally {
            bitmap.recycle()
        }
    }

    /** The picture the right way up, no larger than it is printed. */
    private fun decode(file: File, width: Int): Bitmap? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
            return ImageDecoder.decodeBitmap(ImageDecoder.createSource(file)) { decoder, info, _ ->
                decoder.allocator = ImageDecoder.ALLOCATOR_SOFTWARE
                val scale = min(1f, width.toFloat() / info.size.width)
                decoder.setTargetSize(
                    max(1, (info.size.width * scale).roundToInt()),
                    max(1, (info.size.height * scale).roundToInt()),
                )
            }
        }
        val options = BitmapFactory.Options().apply { inJustDecodeBounds = true }
        BitmapFactory.decodeFile(file.path, options)
        options.inSampleSize = max(1, options.outWidth / max(1, width))
        options.inJustDecodeBounds = false
        return BitmapFactory.decodeFile(file.path, options)
    }

    private fun styled(runs: List<Map<*, *>>): SpannableStringBuilder {
        val text = SpannableStringBuilder()
        for (run in runs) {
            val start = text.length
            text.append(run["text"] as? String ?: continue)
            fun mark(span: Any) = text.setSpan(span, start, text.length, Spanned.SPAN_EXCLUSIVE_EXCLUSIVE)
            if (run["bold"] == true) mark(StyleSpan(Typeface.BOLD))
            if (run["italic"] == true) mark(StyleSpan(Typeface.ITALIC))
            if (run["underline"] == true) mark(UnderlineSpan())
            if (run["strike"] == true) mark(StrikethroughSpan())
            if (run["code"] == true) {
                mark(TypefaceSpan("monospace"))
                mark(BackgroundColorSpan(CODE))
            }
            (run["highlight"] as? Number)?.let { mark(BackgroundColorSpan(it.toInt())) }
        }
        return text
    }

    private fun layout(text: CharSequence, paint: TextPaint, width: Float): StaticLayout =
        StaticLayout.Builder.obtain(text, 0, text.length, paint, width.toInt())
            .setAlignment(Layout.Alignment.ALIGN_NORMAL)
            .setLineSpacing(0f, SPACING)
            .setIncludePad(true)
            .build()

    private fun paint(size: Float, color: Int = INK, isBold: Boolean = false) =
        TextPaint(Paint.ANTI_ALIAS_FLAG or Paint.LINEAR_TEXT_FLAG or Paint.SUBPIXEL_TEXT_FLAG).apply {
            textSize = size * scale
            this.color = color
            typeface = if (isBold) Typeface.create(face, Typeface.BOLD) else face
        }

    private fun fill(color: Int) = Paint(Paint.ANTI_ALIAS_FLAG).apply { this.color = color }

    private fun stroke(color: Int, width: Float) = fill(color).apply {
        style = Paint.Style.STROKE
        strokeWidth = width
        strokeCap = Paint.Cap.ROUND
        strokeJoin = Paint.Join.ROUND
    }

    private companion object {
        const val PAGE_WIDTH = 595
        const val PAGE_HEIGHT = 842
        const val MARGIN = 50f
        const val LEFT = MARGIN
        const val WIDTH = PAGE_WIDTH - 2 * MARGIN
        const val BOTTOM = PAGE_HEIGHT - MARGIN
        const val INDENT = 20f
        const val MARKER = 22f
        const val BODY = 11.5f
        const val SPACING = 1.2f
        const val PIXELS_PER_POINT = 2.4f

        const val INK = 0xFF1C1B1F.toInt()
        const val MUTED = 0xFF5F6068.toInt()
        const val LINE = 0xFFB9BBC4.toInt()
        const val CODE = 0xFFF0F1F4.toInt()
    }
}
