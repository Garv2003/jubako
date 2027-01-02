---
title: How a real kick and a real dive move
updated: 2027-01-02
---

# How a real kick and a real dive move

Used in Spot Kick (`games/spot_kick/figure.gd`). Owner's words before: "player not kicking like real player".

## What studies say

- A kick has six phases: run-up, standing foot down, backswing, cocking, whip, follow-through ([robot kick paper](https://arxiv.org/html/2407.14612v1)).
- Professionals run up at 24 to 43 degrees to the line of the shot ([kicking review](https://pmc.ncbi.nlm.nih.gov/articles/PMC3786235)).
- A dive begins with a push from the far leg, then the near leg, unlike a jump with both ([goalkeepers](https://www.frontiersin.org/journals/sports-and-active-living/articles/10.3389/fspor.2020.00013/pdf)).

We found no ready prompt that gives a good kick. What helps is to name the phases and when each happens, instead of "realistic".

## What we do (the angles and seconds are our own guess, judged by eye)

- Tables of moments (`BODY`, `WHIP`, `ARMS`, `STEPS`) with a smooth curve between them, not one sine for all limbs.
- Feet on the ground do not slide: `Person.solve` works out thigh and shin from where the foot is. The same finds the arms of the keeper from where the hands are.
- The shoulders turn against the hips, and the free arm goes wide when the standing foot is down.
- A keeper falls after the stretch. So who dives much too early lies on the grass when the ball comes: this is a rule too (`keeper_at`).

## How to check

Make a film strip: one picture for each of about fourteen moments, from the side. One picture of a game never shows bad movement.
