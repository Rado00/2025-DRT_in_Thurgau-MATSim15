# 2025-DRT\_in\_Thurgau-MATSim15

MATSim 15 simulation code for the study of **Demand-Responsive Transport (DRT) as a feeder
to public transport in rural Canton Thurgau (Switzerland)**.

This repository contains the agent-based simulation used to produce the results of the PhD thesis:

> **Muratori, C. (2026).** *Planning and Visual Tools for an Optimal Linking of On-Demand
> Services and Public Transit.* Dissertation (Dr. sc. nat.), University of Zurich (UZH),
> Faculty of Science.

It builds on [MATSim](https://www.matsim.org/) and the
[eqasim](https://github.com/eqasim-org/eqasim-java) discrete mode-choice framework.

**Related repository** — prediction/screening tool, output data and supplementary material:
`Muratori_Thesis_2026_Open_Repo` (see the thesis for the DOI).

---

## Repository structure

```
2025-DRT_in_Thurgau-MATSim15/
├── README.md
├── .gitignore
└── abmt2025/                              # Maven project
    ├── pom.xml                            # dependencies + build (shaded JAR)
    ├── requirements.txt                   # Python deps for the setup/analysis helpers
    ├── autoRun_DRT_parallel_and_analyse.sh      # ← main cluster entry point (DRT scenario)
    ├── autoRun_Baseline_parallel_and_analyse.sh # baseline scenario (no DRT)
    ├── autoRun_DRT_sequential.sh                # sequential variant of the DRT run
    └── src/main/
        ├── java/abmt2025/project/
        │   ├── mode_choice/              # eqasim mode-choice model:
        │   │                             #   RunSimulation_DRT / RunSimulation_Baseline (entry points),
        │   │                             #   estimators, predictors, variables, routing, costs
        │   ├── config/                   # scenario configuration helpers
        │   ├── travel_time/              # travel-time utilities
        │   └── utils/                    # network cutting, population sampling, DRT vehicle generation
        └── create_vehicle_xml/
            ├── 01_autoRun_Network_Cutter.sh
            ├── 02_autoRun_Big_Network_Local_Drt.sh
            ├── 03_autoRun_GenerateVehicles.sh
            └── 01_Fleet_files/           # 126 pre-generated DRT fleet definition XMLs (fleet-size sweep)
```

---

## Requirements

- **Java 17** (JDK)
- **Apache Maven 3.9+**
- A **SLURM** HPC cluster for the full runs (the `autoRun_*.sh` scripts submit `sbatch` jobs).
- **Python 3.9+** for the optional setup/analysis helpers (`abmt2025/requirements.txt`).
- Internet access on first build (dependencies from Maven Central, the MATSim repository,
  eqasim's package registry, and JitPack — see `abmt2025/pom.xml`).

Key dependencies (pinned in `pom.xml`): MATSim `2025.0-PR3223`, `matsim-contrib/drt`,
eqasim-java `core` + `switzerland` (commit `ad293ff`).

---

## Configuration (fill in the placeholders first)

Each `autoRun_*.sh` script has a single **`CONFIGURATION — EDIT THESE PATHS`** block near
the top. All machine-specific values there are **placeholders written in capitals** (e.g.
`INSERIRE_PATH_PROGETTO`, `INSERIRE_PATH_DATI`, `INSERIRE_PATH_ANALISI`,
`INSERIRE_EMAIL_PER_NOTIFICHE_SLURM`, and — for the vehicle-generation helper —
`INSERIRE_PATH_CONDA`). Before running, open the script, find that block and replace every
`INSERIRE_...` value with the path valid on your own system; nothing else needs to be edited
to point the script at your environment. (The DRT fleet files are referenced relative to
`INSERIRE_PATH_PROGETTO`, so once the project path is set they resolve automatically.)

Input data (network, synthetic population, facilities, zone shapefiles) are **not included**
in this repository (large, partly derived from third-party sources such as Swiss Federal data
and the eqasim Switzerland pipeline). The **DRT fleet definition files** are provided under
`src/main/create_vehicle_xml/01_Fleet_files/`. Simulation **output data** are archived in the
companion repository `Muratori_Thesis_2026_Open_Repo`.

---

## Build

```bash
cd abmt2025
mvn clean package        # produces a shaded JAR in abmt2025/target/
```

---

## Run (on the cluster)

The primary entry point is **`autoRun_DRT_parallel_and_analyse.sh`**. Once the placeholders
are filled in, from the `abmt2025/` folder run:

```bash
bash autoRun_DRT_parallel_and_analyse.sh
```

What the script does, end to end:

1. Uses the paths from the `CONFIGURATION` block you edited.
2. Builds the Maven project (`mvn package`).
3. Generates a scenario-specific config from the template by substituting the DRT parameters
   defined at the top of the script (fleet file, service-area shapefile, fare, wait-time and
   detour constraints, mode-choice calibration `ALPHA_*` / `BETA_*`).
4. Submits an `sbatch` job that runs `abmt2025.project.mode_choice.RunSimulation_DRT`.
5. Optionally runs the downstream Python analysis (`RUN_ANALYSIS=true`) and cleans up
   intermediate iteration folders and large event files (`CLEAN_ITERATIONS`,
   `DELETE_EVENTS_FILE`).

The key experiment settings are grouped at the top of the script (`LAST_ITERATION`,
`DRT_CONFIG`, `SIM_ID`, `FLEET_FILE`, `SHAPE_FILE`, and the DRT / calibration parameters).

Companion scripts:
- `autoRun_Baseline_parallel_and_analyse.sh` — runs the no-DRT baseline
  (`RunSimulation_Baseline`), needed as the reference scenario.
- `autoRun_DRT_sequential.sh` — sequential version of the DRT run for smaller experiments.

The helper scripts under `src/main/create_vehicle_xml/` prepare the network and generate the
DRT vehicle/fleet files.

---

## Citation

```bibtex
@phdthesis{Muratori2026,
  author = {Muratori, Corrado},
  title  = {Planning and Visual Tools for an Optimal Linking of On-Demand Services and Public Transit},
  school = {University of Zurich},
  year   = {2026},
  type   = {PhD thesis}
}
```

---

## License

Original code in this repository is released under the **MIT License** (see the `LICENSE`
file). MATSim, its contribs and eqasim are distributed under their own licenses (mainly
GPL/LGPL); this repository depends on them but does not redistribute their source.

---

## Contact

Corrado Muratori — <corrado.muratori00@gmail.com> · ORCID [0009-0004-6338-1047](https://orcid.org/0009-0004-6338-1047)
- ZHAW, Institute of Data Analysis and Process Design (IDP), Winterthur, Switzerland
- University of Zurich, Geographic Information Visualization and Analysis (GIVA), Zurich, Switzerland
