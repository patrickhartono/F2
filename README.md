# F2 — Original Performance Version

**Patrick Hartono**

*F2* is a live electroacoustic audiovisual performance that reflects on the May 1998 riots in Indonesia through procedural imagery, projected text, and live vocal processing. The work addresses racial and sexual violence.

This repository documents the original performance version of *F2*. The later AI-based version is a separate project (future research).

## Read the paper

### [Intermediality Beyond Synchronisation: Text as a compositional agent in electroacoustic audiovisual performance](https://doi.org/10.1017/S1355771826101605)

*Patrick Hartono · Organised Sound*

What role can projected text play when sound, image, and text each follow their own timeline? Using *F2* as a case study, I examine how text guides attention and shapes what audiences hear and see.

[![F2 live performance with projected text and procedural visuals. Click to read the paper.](Images/perform/Performance-1.jpg)](https://doi.org/10.1017/S1355771826101605)

*Photograph by Shasha.*

**[Read the article in Organised Sound →](https://doi.org/10.1017/S1355771826101605)**

## Premiere at Manifold 2.0

I premiered *F2* in July 2025 at **Manifold 2.0**, the Goldsmiths School of Computing staff and alumni showcase at St James Hatcham in London. [Manifold 2.0 exhibition record](https://threadsafe.art/topologia-muralhas-e-memoria/) · [Performance reel on Instagram](https://www.instagram.com/reel/DOzBYcSDLMY/)

![The performer at a laptop and microphone beneath a passage of projected text](Images/perform/Performance-2.JPG)

*Photograph by Stathis Doganis.*

## How the system works

TouchDesigner turns documentary footage into moving point geometry and composites the resulting imagery with timed text. A cue table controls the projected sequence. SuperCollider processes live voice through concatenative synthesis and runs independently of the projection timeline.

![System diagram showing the visual and text paths in TouchDesigner and the separate SuperCollider audio path](figures/F2-system-pipeline.svg)

## Running the project

### TouchDesigner

1. Keep the folder layout intact and open [TD/F2.toe](TD/F2.toe). The project was tested in TouchDesigner **2025.33230**.
2. In `/project1`, select `Control_Window` and pulse **Open as Separate Window**. Click **Projection** to open the output.
3. **Start** begins the projection cues. **Restart** starts again from zero. **Reset** returns to the content warning and stops both timers.

The intro appears at **00:05**, the procedural visuals and text begin at **00:10**, and the closing image appears at **12:30**. The transparent network boxes explain each stage directly in the project.

#### Bring your own footage

I used archival documentary footage filmed during the May 1998 events in Indonesia. I do not have permission to redistribute that footage, so the four original clips are omitted from this repository.

1. Choose four MP4 clips you have permission to use. The original clips were 16:9.
2. Create a `vid/` folder beside `TD/`. Save your clips as `vid/1.mp4`, `vid/5.mp4`, `vid/6.mp4`, and `vid/7.mp4`.
3. Open or reopen `TD/F2.toe`. To use different filenames or another location, open `/project1` and set the **File** parameter on the four Movie File In TOPs named `1a`, `5a`, `6a`, and `7a`.

### SuperCollider

Run SuperCollider separately from TouchDesigner. The repository includes two source files.

- **Original concatenative patch** — [SC/concatenated-Final.scd](SC/concatenated-Final.scd). It uses `Concat2` and the included [Fragments of Resonance.wav](SC/audio/Fragments%20of%20Resonance.wav).
- **Bangkok live set** — [SC/BKK/BKK_SET.scd](SC/BKK/BKK_SET.scd). See the [stage notes](SC/BKK/PERFORM.md) for the stage cues and recording setup.

For a different machine, check the audio device and the sample or recording paths in your working copy before running the relevant set.

## How to cite

Cite the paper when you refer to the research. Cite the project when you use or discuss the TouchDesigner or SuperCollider files. If your work draws on both, please cite both.

**Paper**

Hartono, P. (2026). Intermediality beyond synchronisation: Text as a compositional agent in electroacoustic audiovisual performance. *Organised Sound, 31*(3), 478–488. [DOI](https://doi.org/10.1017/S1355771826101605)

**Project**

Hartono, P. *F2 — Original Performance Version* [TouchDesigner and SuperCollider project files]. [GitHub](https://github.com/patrickhartono/F2)

```bibtex
@article{hartono2026intermediality,
  author  = {Hartono, Patrick},
  title   = {Intermediality Beyond Synchronisation: Text as a
             Compositional Agent in Electroacoustic Audiovisual Performance},
  journal = {Organised Sound},
  year    = {2026},
  volume  = {31},
  number  = {3},
  pages   = {478--488},
  doi     = {10.1017/S1355771826101605}
}

@misc{hartono-f2,
  author       = {Hartono, Patrick},
  title        = {{F2}: Original Performance Version},
  howpublished = {TouchDesigner and SuperCollider project files},
  url          = {https://github.com/patrickhartono/F2}
}
```

## Copyright and permission

**© Patrick Hartono**

I give you permission to use, adapt, and share the original project materials I own for non-commercial purposes. Just promise me you’ll take it further and make something better than I did. If you build on *F2*, please credit me and link back to the project. Share what you learn with the community, and help each other along the way.

Third-party material, including documentary footage and any photographs owned by others, remains subject to its own terms. The journal article has its own [CC BY-NC-ND 4.0 licence as published by Cambridge University Press](https://www.cambridge.org/core/journals/organised-sound/article/intermediality-beyond-synchronisation-text-as-a-compositional-agent-in-electroacoustic-audiovisual-performance/8905C991911C88F5CC449F3A4EFE6FDC).

## A farewell to Goldsmiths

That evening also became my farewell concert for my friends, colleagues, and students in Computational Arts at Goldsmiths. It was a goodbye I had never planned or imagined. Thank you all for the time we shared and for everything we made and learned together.

![The performer thanking the audience in front of the projected farewell message](Images/perform/DSCF7591.JPG)

*Photograph by Stathis Doganis.*
