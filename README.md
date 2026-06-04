# Cable Digital Twin for TDR-Based Partial Discharge Localisation

## Repository Structure

```text
mv-cable-digital-twin-tdr/
│
├── models/
│   ├── CP1_TDR_straight_cable/
│   ├── CP2_PD_injection/
│   ├── CP3_fault_resistance_sweep/
│   ├── CP5_length_variation/
│   ├── CP5_location_variation/
│   └── branched_network_model/
│
├── scripts/
│
├── results/
│   ├── figures/
│   ├── tables/
│   └── exported_data/
│
│
└── README.md
```



## Software Requirements

The project was developed using:

* MATLAB
* Simulink
* Simscape Electrical
* MATLAB scripts for signal processing and result analysis

The models should be opened and run in MATLAB with the required Simulink and Simscape toolboxes installed. Each model is associated with script to run and get required outputs.

## How to Run the Project

1. Clone or download the repository.
2. Open MATLAB.
3. Set the repository folder as the current working directory.
4. Open the required Simulink model from the `models/` folder.
5. Run the associated MATLAB setup or analysis script from the `scripts/` folder, where applicable.
6. Run the Simulink model.
7. Review the generated voltage responses, time-delay measurements, location estimates, and error calculations.
8. Exported figures and processed results can be stored in the `results/` folder.

## Main Simulation Cases

The project includes several modelling and simulation cases:

### Straight Cable TDR Model

A straight cable model is used to simulate the propagation of an injected pulse and the reflected response from a fault or impedance discontinuity. This case is used to demonstrate the basic Time Domain Reflectometry principle.

### Partial Discharge Injection Model

A partial discharge event is represented as an impulsive signal injected at a known location along the cable. The measured signal at the observation point is used to estimate the discharge location.

### Fault Resistance Sweep

Different fault resistance values are tested to examine how the strength and clarity of the reflected signal changes with fault severity. This helps assess the sensitivity of the localisation method to soft-fault conditions.

### Cable Length and Location Variations

Additional cases are used to test different cable lengths and discharge locations. These simulations examine whether the localisation method remains consistent when the geometry of the cable model changes.

### Branched Network Model

A branched cable configuration is included to represent a more complex network topology. This case is used to observe how branch reflections affect the measured signal and the interpretation of travelling-wave responses.

## Output Metrics

The main outputs used to evaluate the model are:

* Measured time delay between signal components
* Estimated fault or discharge location
* Absolute location error
* Percentage location error
* Voltage response plots at the observation point
* Comparison between known and estimated locations

This repository is submitted as supporting evidence for the individual project module.

**Student:** Venkata Narayana 
**Module:** Individual Project - ENGP5501
**Course:** Electronics Engineering
**Supervisor:** Dr Antonella Ragusa
**Project Area:** Digital twin modelling, medium-voltage cable monitoring, partial discharge localisation, and Time Domain Reflectometry

## Notes

The repository is intended for academic evaluation and project documentation. The uploaded files should correspond to the final report, project log book, MATLAB scripts, Simulink models, and generated results used during the project.
