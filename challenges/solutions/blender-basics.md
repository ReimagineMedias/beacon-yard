# Blender basics, level 3

Starts from `m06-drone-wrench`.

There is no Luau test. The acceptance is this checklist and a screenshot of Blender's statistics.

## Traffic cone

Model a new prop in a new file. Do not overwrite the coin or drone source files.

1. Object name `TrafficCone`. One mesh.
2. Scene units left so 1 Blender unit is 1 stud, the same rule the course meshes in `assets/templates/` use.
3. Height about 2.5 studs. A real cone is near 70 cm, and the units page defines 1 stud as 28 cm. Base diameter about 1.2 studs.
4. Origin at the center of the base, so the cone sits on the ground instead of floating at its midpoint.
5. Object, Apply, All Transforms. Object scale reads 1, 1, 1.
6. Triangulate. Triangle count under 500. The generator cap of 249 is for the coin, drone, and crystal bake. This hand model uses the looser exercise cap.
7. Screenshot the viewport with the statistics overlay readable, the object selected, and the origin visible.

Save `traffic-cone.blend` somewhere you can find it if you want the next chapter to import it.
