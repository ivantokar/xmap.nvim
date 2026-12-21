package demo;

import java.util.List;
import java.util.Map;

// TODO: split into modules
/** A shape with an area. */
public sealed interface Shape permits Circle, Square {
    double area();
}

public record Circle(double r) implements Shape {
    public double area() {
        return Math.PI * r * r;
    }
}

@FunctionalInterface
interface Visitor<T> {
    T visit(Shape shape);
}

public enum Color {
    RED("red"),
    GREEN("green");

    private final String label;

    Color(String label) {
        this.label = label;
    }
}

public abstract class Service<T extends Comparable<T>> {
    private final Map<String, List<T>> cache = new java.util.HashMap<>();

    public Service() {
        super();
    }

    @Override
    public synchronized <R> Map<String, List<R>> transform(
            List<T> input,
            int limit) throws Exception {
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

    protected abstract void handle(T item);

    public static void main(String[] args) {
        Runnable r = new Runnable() {
            public void run() {}
        };
    }

    static class Inner {
        int count() { return 1; }
    }
}

@interface Marker {
    String value() default "";
}
