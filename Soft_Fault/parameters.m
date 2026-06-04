clear; clc;

%% Cable and fault geometry

L_total_km = 2.0;          % Total cable length [km]
x_fault_km = 0.8;          % Intended fault location from observation point [km]

N_sections = 40;           % Number of RLGC ladder sections
dx_m = (L_total_km * 1000) / N_sections;
dx_km = dx_m / 1000;

fault_index = round((x_fault_km / L_total_km) * N_sections);
x_fault_actual_km = fault_index * dx_km;

if L_total_km > 2
    error('Line length must not be greater than 2 km for the revised CP3 model.');
end

%% Transmission-line parameters

Z0 = 50;                   % Characteristic impedance [ohm]
v_prop = 1.6e8;            % Propagation velocity [m/s]

L_per_m = Z0 / v_prop;     % Inductance per metre [H/m]
C_per_m = 1 / (Z0 * v_prop); % Capacitance per metre [F/m]

R_per_km = 0.1;            % Simple conductor resistance [ohm/km]
R_per_m = R_per_km / 1000;

Rseg = R_per_m * dx_m;
Lseg = L_per_m * dx_m;
Cseg = C_per_m * dx_m;

%% Source, load and fault values

R_source = Z0;             % Matched source resistance [ohm]
R_load = Z0;               % Matched far-end load [ohm]

% Fault resistance sweep.
% 1 ohm behaves like a hard fault.
% Higher values represent weaker shunt faults.
R_fault_values = [1 100 1e3 10e3 100e3];

% Initial value used when the Simulink model is built.
R_fault = R_fault_values(1);

%% TDR pulse

pulse_amp = 1;             % Pulse amplitude [V]
pulse_delay = 5e-6;        % Pulse injection time [s]

pulse_rise = 0.2e-6;       % Rise time [s]
pulse_flat = 1.0e-6;       % Flat-top time [s]
pulse_fall = 0.2e-6;       % Fall time [s]

%% Simulation settings

t_stop = 80e-6;            % Simulation stop time [s]
max_step = 2e-8;           % Maximum solver step [s]

%% Pulse timeseries for From Workspace block

t_pulse = [
    0
    pulse_delay
    pulse_delay + pulse_rise
    pulse_delay + pulse_rise + pulse_flat
    pulse_delay + pulse_rise + pulse_flat + pulse_fall
    t_stop
];

v_pulse = [
    0
    0
    pulse_amp
    pulse_amp
    0
    0
];

tdr_pulse = timeseries(v_pulse, t_pulse);

%% Expected active TDR timing

expected_delay_s = 2 * (x_fault_actual_km * 1000) / v_prop;
expected_reflection_time_s = pulse_delay + expected_delay_s;

%% Display summary

fprintf('\nCheckpoint 3 parameters loaded.\n');
fprintf('Total cable length:        %.3f km\n', L_total_km);
fprintf('Intended fault location:   %.3f km\n', x_fault_km);
fprintf('Actual ladder fault node:  %.3f km\n', x_fault_actual_km);
fprintf('Number of ladder sections: %d\n', N_sections);
fprintf('Section length:            %.3f km\n', dx_km);
fprintf('Rseg:                      %.6g ohm\n', Rseg);
fprintf('Lseg:                      %.6g H\n', Lseg);
fprintf('Cseg:                      %.6g F\n', Cseg);
fprintf('Expected TDR delay:        %.3f us\n', expected_delay_s * 1e6);
fprintf('Expected reflection time:  %.3f us\n\n', expected_reflection_time_s * 1e6);