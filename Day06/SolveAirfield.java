import ghidra.app.script.GhidraScript;
import ghidra.program.model.address.Address;
import ghidra.program.model.listing.*;
import ghidra.program.model.scalar.Scalar;

import java.util.*;

// In the latest development of what some might call madness and i call boredom, ghidra will now solve 
// advent of code for me

public class SolveAirfield extends GhidraScript {

    private final Map<Address, Long> lights = new HashMap<>();
    private final Map<Long, Set<Long>> graph = new HashMap<>();

    // recover the ID embedded inside a light function
    private Long recoverId(Function function) {

        InstructionIterator instructions =
            currentProgram.getListing().getInstructions(
                function.getBody(), true
            );

        while (instructions.hasNext()) {
            Instruction instruction = instructions.next();

            if (!instruction.getMnemonicString()
                            .equalsIgnoreCase("MOV"))
                continue;

            // looking for mov [RBP - offset], immediate
            if (instruction.getNumOperands() != 2)
                continue;

            String destination =
                instruction.getDefaultOperandRepresentation(0);

            if (!destination.contains("RBP"))
                continue;

            Object[] operands = instruction.getOpObjects(1);

            for (Object operand : operands) {
                if (operand instanceof Scalar) {
                    Scalar scalar = (Scalar) operand;

                    return scalar.getUnsignedValue();
                }
            }
        }

        return null;
    }

    // figure out which functions are actually lights
    private void recoverLights() throws Exception {

        FunctionIterator functions =
            currentProgram.getFunctionManager().getFunctions(true);

        while (functions.hasNext()) {
            monitor.checkCancelled();

            Function function = functions.next();

            if (function.isExternal() || function.isThunk())
                continue;

            Long id = recoverId(function);

            if (id == null)
                continue;

            if (graph.containsKey(id))
                throw new IllegalStateException(
                    "Duplicate light ID: " + id
                );

            lights.put(function.getEntryPoint(), id);
            graph.put(id, new HashSet<>());
        }

        println("Recovered lights: " + lights.size());
    }

    // function calls are wires now
    private void recoverConnections() throws Exception {

        for (Map.Entry<Address, Long> entry : lights.entrySet()) {
            monitor.checkCancelled();

            Function function =
                getFunctionAt(entry.getKey());

            long source = entry.getValue();

            for (Function called :
                    function.getCalledFunctions(monitor)) {

                Long destination =
                    lights.get(called.getEntryPoint());

                if (destination == null)
                    continue;

                // wires are undirected
                graph.get(source).add(destination);
                graph.get(destination).add(source);
            }
        }

        long connections = 0;

        for (Set<Long> neighbors : graph.values())
            connections += neighbors.size();

        println("Recovered connections: " + connections / 2);
    }

    // peel away the outside of the airfield until nothing
    // but the middle remains
    private long solve() throws Exception {

        Set<Long> remaining =
            new HashSet<>(graph.keySet());

        int round = 0;

        while (remaining.size() > 1) {
            monitor.checkCancelled();

            Set<Long> boundary = new HashSet<>();

            for (long id : remaining) {
                int degree = 0;

                for (long neighbor : graph.get(id)) {
                    if (remaining.contains(neighbor))
                        degree++;
                }

                if (degree < 4)
                    boundary.add(id);
            }

            if (boundary.isEmpty())
                throw new IllegalStateException(
                    "No boundary vertices found"
                );

            remaining.removeAll(boundary);

            println(
                "Round " + (++round) + ": " + remaining.size() +
                " lights remaining"
            );
        }

        if (remaining.size() != 1)
            throw new IllegalStateException(
                "Grid does not have a unique center"
            );

        return remaining.iterator().next();
    }

    // represent a light's coordinates and possible transformations
    private record Point(long x, long y) {

        Point add(Point p) {
            return new Point(x + p.x, y + p.y);
        }

        Point subtract(Point p) {
            return new Point(x - p.x, y - p.y);
        }

        Point transform(int orientation) {
            return switch (orientation) {
                case 0 -> new Point( x,  y);
                case 1 -> new Point(-y,  x);
                case 2 -> new Point(-x, -y);
                case 3 -> new Point( y, -x);
                case 4 -> new Point(-x,  y);
                case 5 -> new Point(-y, -x);
                case 6 -> new Point( x, -y);
                case 7 -> new Point( y,  x);

                default -> throw new IllegalArgumentException(
                    "Invalid orientation"
                );
            };
        }

        @Override
        public String toString() {
            return x + "," + y;
        }
    }

    // how many function calls away is everything
    private Map<Long, Integer> distances(long start)
            throws Exception {

        Map<Long, Integer> distance = new HashMap<>();
        Deque<Long> pending = new ArrayDeque<>();

        distance.put(start, 0);
        pending.add(start);

        while (!pending.isEmpty()) {
            monitor.checkCancelled();

            long current = pending.removeFirst();
            int next = distance.get(current) + 1;

            for (long neighbor : graph.get(current)) {
                if (!distance.containsKey(neighbor)) {
                    distance.put(neighbor, next);
                    pending.addLast(neighbor);
                }
            }
        }

        return distance;
    }

    // reconstruct the geometry of the airfield from its call graph
    private Map<Long, Point> reconstructGrid()
            throws Exception {

        int size = (int) Math.sqrt(graph.size());
        int length = size - 1;

        if ((long) size * size != graph.size())
            throw new IllegalStateException("Invalid square grid");

        List<Long> corners = new ArrayList<>();

        // corners only have two outgoing calls
        for (long id : graph.keySet()) {
            if (graph.get(id).size() == 2)
                corners.add(id);
        }

        if (corners.size() != 4)
            throw new IllegalStateException("Expected four corners");

        Collections.sort(corners);

        long origin = corners.get(0);

        Map<Long, Integer> da = distances(origin);

        // find a corner adjacent to our arbitrary origin
        long adjacent = corners.stream()
            .filter(id -> da.getOrDefault(id, -1) == length)
            .findFirst()
            .orElseThrow();

        Map<Long, Integer> db = distances(adjacent);

        Map<Long, Point> coordinates = new HashMap<>();

        // derive coordinates from the two shortest-path distances
        for (long id : graph.keySet()) {
            long x = (da.get(id) - db.get(id) + length) / 2;
            long y = da.get(id) - x;

            coordinates.put(id, new Point(x, y));
        }

        println("Grid dimensions: " + size + "x" + size);
        println("Corner lights: " + corners);
        println("Origin light: " + origin);
        println("Adjacent corner: " + adjacent);

        return coordinates;
    }

    // apparently the elves also want the grid rotated correctly
    private Point solvePart2() throws Exception {
        Map<Long, Point> coordinates = reconstructGrid();
        Point expected1 = new Point(47, 30);
        Point expected2 = new Point(29, 59);
        Point expected3 = new Point(56, 35);
        Point light1 = coordinates.get(1L);
        Point light2 = coordinates.get(2L);
        Point light3 = coordinates.get(3L);
        Point target = coordinates.get(2026L);

        if (light1 == null || light2 == null ||
            light3 == null || target == null)
            throw new IllegalStateException("Missing required light");

        println("Unoriented light 1: " + light1);
        println("Unoriented light 2: " + light2);
        println("Unoriented light 3: " + light3);
        println("Unoriented light 2026: " + target);

        // try every possible rotation and reflection
        for (int orientation = 0; orientation < 8; ++orientation) {

            Point translation = expected1.subtract(
                light1.transform(orientation)
            );

            Point p2 = light2.transform(orientation).add(translation);
            Point p3 = light3.transform(orientation).add(translation);

            if (!p2.equals(expected2) || !p3.equals(expected3))
                continue;

            println("Orientation: " + orientation);
            println("Translation: " + translation);

            return target.transform(orientation).add(translation);
        }

        throw new IllegalStateException("No valid orientation found");
    }

    @Override
    public void run() throws Exception {

        recoverLights();
        recoverConnections();

        println("Part 1: " + solve());
        println("Part 2: " + solvePart2());
    }
}