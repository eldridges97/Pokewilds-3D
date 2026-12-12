# Creature Game 3D

(Package id stays com.pokewilds.proto3d so phone installs update in place and keep saves.)

Rewrite of Pokewilds' world as real 3D: a height map with terraces and cliff
faces, a fixed 3/4 camera, billboard sprites (Gen 5 style). Godot 4.7,
mobile renderer. Game data and logic will be brought over from
PW_Godot_build once the world holds up on a phone.

Run: open in Godot 4.7 and press Play. Test shots:
`PW3D_SHOT=<prefix> godot --path . -- <seed> <type>`.
