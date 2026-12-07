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

    @Override
    public void run() throws Exception {

        recoverLights();
        recoverConnections();
        println("Part 1: " + solve());
    }
}