# Other art tools, level 3

Starts from `m13-art-pass`. A checklist with no Luau test: a plan is not something Studio can run.

Show this only after you have written your own sheet.

## Goal

A one-page pipeline sheet for the ground enemy that `m08-crawler` adds.

## What a good sheet has

1. **The asset in one line**: name, size in studs, what it does in the yard.
2. **One row per stage**: model, UV unwrap, textures, rig, export, import. Each row names a tool, its price (or "free"), and the file it hands on.
3. **Free first.** Blender for the model, an ambientCG set for the textures, Studio's Importer. A paid tool needs a reason written next to it.
4. **The rig decision.** The crawler walks, so it moves. Say whether you would use Motor6D joints on separate parts (what the m13 drone does) or bones in one skinned mesh, and what script turns them. Roblox does not replicate `Bone.Transform` or `Motor6D.Transform`, so a spin or a walk cycle that is only a look runs on each client.
5. **The rules from the earlier lessons**: 1 Blender unit is 1 stud, apply all transforms, origin where the prop pivots, object names the code looks up, triangles well under the 20,000 limit.
6. **Every texture has a source and a licence.** CC0 sets go in `assets/textures/CREDITS.md`. Ids stay in the git-ignored `Ids.local.luau`.
7. **Which files stay out of Git**: `.blend` sources and painter projects live with the artist, not in the repo, which keeps only id-free templates.

## Check yourself

- Could a teammate who has never opened your tools produce the asset from the sheet alone?
- Is there any price or claim on it that you did not check?
