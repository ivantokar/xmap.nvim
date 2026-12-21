// Sample Kotlin file for xmap.nvim: classes, objects, functions and comments.
// Open it with `make test-kotlin` to see how the minimap renders each construct.

package demo

import kotlin.collections.List

// TODO: split this file into one declaration per file
// A type alias for a callback.
typealias Handler = (String) -> Unit

// Interface members are listed as methods.
interface Shape {
    fun area(): Double
}

// `fun interface` is a single-method interface and is shown as an interface.
fun interface Visitor<T> {
    fun visit(shape: Shape): T
}

// Enum entries are not listed, members of the enum are.
enum class Color(val label: String) {
    RED("red"),
    GREEN("green");

    fun describe() = "color $label"
}

// Modifiers such as sealed, data and open never hide the declaration.
sealed class Result<out T> {
    data class Ok<T>(val value: T) : Result<T>()
    object Failure : Result<Nothing>()
}

// Annotations are stripped before matching.
@Suppress("unused")
open class Service(private val name: String) : Shape {
    // Companion objects are shown with their name when they have one.
    companion object Factory {
        const val VERSION = 1
        fun create(): Service = Service("x")
    }

    // MARK: - Shape
    override fun area(): Double {
        // A function nested in another function is a plain function, not a method.
        fun helper(x: Int): Int {
            return x * 2
        }
        // Members of an object expression count as methods.
        val value = object : Runnable {
            override fun run() {}
        }
        // FIXME: the helper result is truncated for large inputs
        return helper(2).toDouble()
    }

    // Type parameters, receivers and multi-line parameter lists are handled.
    suspend fun <T> List<T>.second(
        index: Int,
    ): T {
        fun nested() = 1
        return this[index]
    }

    private inline fun `back ticked`(a: Int) = a
}

// A singleton object.
object Registry {
    fun register(item: Shape) {}
}

// A top-level function.
fun main() {
    println("hi")
}
