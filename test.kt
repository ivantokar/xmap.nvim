package demo

import kotlin.collections.List

// TODO: split into modules
typealias Handler = (String) -> Unit

interface Shape {
    fun area(): Double
}

fun interface Visitor<T> {
    fun visit(shape: Shape): T
}

enum class Color(val label: String) {
    RED("red"),
    GREEN("green");

    fun describe() = "color $label"
}

sealed class Result<out T> {
    data class Ok<T>(val value: T) : Result<T>()
    object Failure : Result<Nothing>()
}

@Suppress("unused")
open class Service(private val name: String) : Shape {
    companion object Factory {
        const val VERSION = 1
        fun create(): Service = Service("x")
    }

    override fun area(): Double {
        fun helper(x: Int): Int {
            return x * 2
        }
        val value = object : Runnable {
            override fun run() {}
        }
        return helper(2).toDouble()
    }

    suspend fun <T> List<T>.second(
        index: Int,
    ): T {
        fun nested() = 1
        return this[index]
    }

    private inline fun `back ticked`(a: Int) = a
}

object Registry {
    fun register(item: Shape) {}
}

fun main() {
    println("hi")
}
