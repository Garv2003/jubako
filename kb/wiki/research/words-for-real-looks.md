---
title: Words that make an AI helper build things that look real
updated: 2027-01-01
---

# Words that make an AI helper build things that look real

**Question.** How do people ask for realistic looks, and what does that mean for cars and characters made by code?

## Found

- There is little written about tested wording. No source measured which words work. What people do name is the material, the light and the check afterwards.
- **Material:** car paint is a partly metal base under a separate, very smooth clear coat ([source](https://threejsresources.com/guides/physical-material)).
- **Shape:** get the proportions and the stance right with plain shapes first. Wheel arches, where the body swells over the wheels, give a car its stance ([source](https://www.tripo3d.ai/blog/explore/how-to-make-a-car-3d-model)). Soft edges matter because they catch light ([source](https://80.lv/articles/creating-a-sedan-like-3d-car-using-unreal-engine-5)).
- **Loop:** an agent can build, look at a picture of the result, and correct itself ([source](https://abratabia.com/ai-game-art/modeling-by-code.php)).

These come from search summaries; the pages were not read in full.

## What we ask for

1. The thing and its parts: cab, windscreen, mirrors, rims with spokes, mudguards.
2. Proportions: where it is widest, how high the glass begins, how low it sits.
3. Each material by name: clear coat, glass, rubber, metal, cloth.
4. The light: one key light, pale edges (fresnel), a shadow where it touches the ground, headlights on the road.
5. The limits: black, white and one colour, one mesh, under 16 ms a frame.
6. A close picture from two sides, then fix what is wrong, then look again.

The last one helped most here: in small pictures the new car looked right, and only the close one showed that its body was inside out. (Our own experience, one case.)

## Made with it

`shared/stage/motor.gd` makes cars and lorries, `Clay.loft()` the smooth bodies, `motor.gdshader` the materials, and `Shapes.sphere()` gives flat characters a round look. See [[decisions/0008-places-made-by-code]].
