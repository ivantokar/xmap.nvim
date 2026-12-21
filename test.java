// Sample Java file for xmap.nvim: types, methods, constructors and comments.
// Open it with `make test-java` to see how the minimap renders each construct.

package demo;

import java.util.List;
import java.util.Map;

// TODO: split this file into one type per file
/** A shape with an area. */
public sealed interface Shape permits Circle, Square {
    double area();
}

// Records get their own entry; the compact form has no body to fold.
public record Circle(double r) implements Shape {
    public double area() {
        return Math.PI * r * r;
    }
}

// Annotations on their own line are skipped, the declaration below is what shows up.
@FunctionalInterface
interface Visitor<T> {
    T visit(Shape shape);
}

// Enum constants are not listed, but the constructor below is.
public enum Color {
    RED("red"),
    GREEN("green");

    // Fields are intentionally not shown in the minimap.
    private final String label;

    Color(String label) {
        this.label = label;
    }
}

// A generic abstract class with the usual mix of members.
public abstract class Service<T extends Comparable<T>> {
    private final Map<String, List<T>> cache = new java.util.HashMap<>();

    // MARK: - Construction
    public Service() {
        super();
    }

    // The signature spans several lines; it is recognized on the first one.
    @Override
    public synchronized <R> Map<String, List<R>> transform(
            List<T> input,
            int limit) throws Exception {
        // Control flow must never be reported as a method.
        // FIXME: limit is not validated against the cache size
        if (input.isEmpty()) {
            return null;
        } else if (limit > 0) {
            throw new IllegalStateException("limit");
        }
        for (T item : input) {
            System.out.println(item);
        }
        return new java.util.HashMap<>();
    }

    // Abstract methods end in a semicolon instead of a body.
    protected abstract void handle(T item);

    public static void main(String[] args) {
        // Anonymous classes are not declarations, but their methods are.
        Runnable r = new Runnable() {
            public void run() {}
        };
    }

    static class Inner {
        int count() { return 1; }
    }
}

// Annotation types are listed as interfaces.
@interface Marker {
    String value() default "";
}
