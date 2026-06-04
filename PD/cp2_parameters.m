clear; clc;

%% Cable and PD source geometry

L_total_km = 2.0;          % Total cable length [km]
x_pd_km = 0.8;             % Intended PD source location from observation point [km]

N_sections = 40;           % Number of RLGC ladder sections
dx_m = (L_total_km * 1000) / N_sections;
dx_km = dx_m / 1000;

pd_index = round((x_pd_km / L_total_km) * N_sections);
x_pd_actual_km = pd_index * dx_km;

if L_total_km > 2
    error('Line length must not be greater than 2 km for the revised CP2 model.');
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

%% Observation and far-end termination

R_observation = Z0;        % Observation-end termination [ohm]

% A high far-end resistance is used so that the PD pulse reflects from the
% cable end and returns to the observation point.
R_load = 100e3;            % Far-end open-like termination [ohm]

%% PD impulse source

pd_amp = 1e-3;             % PD current impulse amplitude [A]
pd_delay = 5e-6;           % PD event start time [s]

% Short pulse shape for the 2 km model.
pd_rise = 0.2e-6;          % Rise time [s]
pd_flat = 0.8e-6;          % Flat-top time [s]
pd_fall = 0.2e-6;          % Fall time [s]

%% Simulation settings

t_stop = 80e-6;            % Simulation stop time [s]
max_step = 2e-8;           % Maximum solver step [s]

%% PD pulse timeseries for From Workspace block

t_pd = [
    0
    pd_delay
    pd_delay + pd_rise
    pd_delay + pd_rise + pd_flat
    pd_delay + pd_rise + pd_flat + pd_fall
    t_stop
];

i_pd = [
    0
    0
    pd_amp
    pd_amp
    0
    0
];

pd_pulse = timeseries(i_pd, t_pd);

%% Expected PD-source TDR timing

expected_direct_arrival_s = pd_delay + (x_pd_actual_km * 1000) / v_prop;

expected_separation_s = ...
    2 * ((L_total_km - x_pd_actual_km) * 1000) / v_prop;

expected_reflected_arrival_s = ...
    expected_direct_arrival_s + expected_separation_s;

%% Display summary

fprintf('\nCheckpoint 2 parameters loaded.\n');
fprintf('Total cable length:              %.3f km\n', L_total_km);
fprintf('Intended PD location:            %.3f km\n', x_pd_km);
fprintf('Actual ladder PD node:           %.3f km\n', x_pd_actual_km);
fprintf('Number of ladder sections:       %d\n', N_sections);
fprintf('Section length:                  %.3f km\n', dx_km);
fprintf('Rseg:                            %.6g ohm\n', Rseg);
fprintf('Lseg:                            %.6g H\n', Lseg);
fprintf('Cseg:                            %.6g F\n', Cseg);
fprintf('Expected direct arrival:         %.3f us\n', expected_direct_arrival_s * 1e6);
fprintf('Expected direct-reflected delay: %.3f us\n', expected_separation_s * 1e6);
fprintf('Expected reflected arrival:      %.3f us\n\n', expected_reflected_arrival_s * 1e6);