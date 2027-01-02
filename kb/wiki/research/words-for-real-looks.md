---
title: Words that make an AI helper build things that look real
updated: 2027-01-02
---

# Words that make an AI helper build things that look real

**Question.** How do people ask for realistic looks, and what does that mean for cars and characters made by code?

## Found

- There is little written about tested wording. No source measured which words work. What people do name is the material, the light and the check afterwards.
- **Material:** car paint is a partly metal base under a separate, very smooth clear coat ([source](https://threejsresources.com/guides/physical-material)).
- **Shape:** get the proportions and the stance right with plain shapes first. Wheel arches, where the body swells over the wheels, give a car its stance ([source](https://www.tripo3d.ai/blog/explore/how-to-make-a-car-3d-model)). Soft edges matter because they catch light ([source](https://80.lv/articles/creating-a-sedan-like-3d-car-using-unreal-engine-5)).
- **Loop:** an agent can build, look at a picture of the result, and correct itself ([source](https://abratabia.com/ai-game-art/modeling-by-code.php)).

These come from search summaries; the pages were not read in full.

## Characters (these pages were read, except where said)

- Put the most important words first and use 3 to 6 details. Name real materials; "amazing" or "beautiful" say nothing ([source](https://www.meshy.ai/tutorials/3d-prompt-guide)).
- Get the outline right before any detail, and check it very small, at 64 by 64. Make hands and feet a little too big. Do not make both sides the same ([source](https://nhance-school.com/articles/stylized-character-workflow)).
- Round shapes look friendly, square ones steady, pointed ones dangerous ([source](https://propgon.com/en/shape-language-game-art-3d-modeling-fundamentals/)).
- Body parts that melt into each other (a smooth union) have no doll joints; too much melting makes a blob ([source](https://iquilezles.org/articles/smin)).
- Light that wraps round the body, and a pale rim, make people stand out. Valve calls the first half Lambert ([slides](https://cdn.fastly.steamstatic.com/apps/valve/2008/GDC2008_StylizationWithAPurpose_TF2.pdf), read only as a search summary).

What made ours look like dolls: separate balls and sticks for each part, dots for eyes, no cloth folds, no hands.

## Buildings and castles (from search summaries, pages not read in full)

- Sellers of castle models name parts and one state of the stone: crenellations, narrow slit windows, large weathered blocks ([source](https://www.cgtrader.com/3d-models/architectural/engineering/medieval-stone-castle-wall-with-ivy)). A scene prompt lists moat, gatehouse, towers, walls and a central keep ([source](https://open-design.ai/prompts/explorable-medieval-castle-3d-physics-design-prompt/)).
- Houses made by rule start with the mass and its setbacks, then split the front into floors, then windows and cornices ([paper](https://course.khoury.northeastern.edu/cs5150f14/readings/muller_buildings.pdf)). Doors stand on the street and no window is cut by another wall.
- No source measured which words work best.

Words that gave our castles: a foot that leans out, rows of stones half over each other, each with its own tone, dark streaks of rain, brackets under a wider gallery, battlements, slate roof that flares at the eaves, arch of wedge stones with a portcullis, warm light in few windows, a pennant; and the same castle broken in three steps.

## What we ask for

1. The thing and its parts: cab, windscreen, mirrors, rims with spokes, mudguards.
2. Proportions: where it is widest, how high the glass begins, how low it sits.
3. Each material by name: clear coat, glass, rubber, metal, cloth.
4. The light: one key light, pale edges (fresnel), a shadow where it touches the ground, headlights on the road.
5. The limits: black, white and one colour, one mesh, under 16 ms a frame.
6. A close picture from two sides, then fix what is wrong, then look again.

The last one helped most here: in small pictures the new car looked right, and only the close one showed that its body was inside out. (Our own experience, one case.)

## Made with it

`tools/people.gd` sculpts people: each layer (skin, shirt, hair) is melted into one skin, with folds, and gets bones. They are saved in `shared/people/`, and `person.gd` turns the bones.

`shared/stage/motor.gd` makes cars and lorries, `Clay.loft()` the smooth bodies, `motor.gdshader` the materials, and `Shapes.sphere()` gives flat characters a round look. See [[decisions/0008-places-made-by-code]].

`shared/stage/mason.gd` builds towers, walls, gates, keeps, houses, crags and city blocks; `masonry.gdshader` lays the stones. `tools/castles.gd` takes the pictures for Hill and Wind, `tools/animals.gd` sculpts and photographs the sheep, the sheepdog and the bird.
