clear; clc;

%% branched PD source localisation

% Main monitored cable
L_total_km = 2.0;
x_pd_km = 0.8;
x_branch_km = 1.2;
L_branch_km = 0.4;

% Main line discretisation
N_sections = 40;
dx_m = (L_total_km * 1000) / N_sections;
dx_km = dx_m / 1000;

% Branch discretisation
N_branch_sections = round(L_branch_km / dx_km);

% Node positions
pd_index = round((x_pd_km / L_total_km) * N_sections);
branch_index = round((x_branch_km / L_total_km) * N_sections);

x_pd_actual_km = pd_index * dx_km;
x_branch_actual_km = branch_index * dx_km;
L_branch_actual_km = N_branch_sections * dx_km;

if L_total_km > 2
    error('The main monitored cable length must not be greater than 2 km.');
end

if pd_index < 1 || pd_index > N_sections
    error('PD source index is outside the main cable section range.');
end

if branch_index < 1 || branch_index > N_sections
    error('Branch index is outside the main cable section range.');
end

%% Cable parameters

Z0 = 50;
v_prop = 1.6e8;

L_per_m = Z0 / v_prop;
C_per_m = 1 / (Z0 * v_prop);

R_per_km = 0.1;
R_per_m = R_per_km / 1000;

Rseg = R_per_m * dx_m;
Lseg = L_per_m * dx_m;
Cseg = C_per_m * dx_m;

%% Observation point and terminations

R_observation = Z0;

% High-resistance terminations are used to create reflected pulses from the
% main far end and from the side branch.
R_load = 100e3;
R_branch_load = 100e3;

%% PD impulse source

pd_amp = 1e-3;
pd_delay = 5e-6;

pd_rise = 0.2e-6;
pd_flat = 0.8e-6;
pd_fall = 0.2e-6;

%% Simulation settings

t_stop = 80e-6;
max_step = 2e-8;

%% PD pulse signal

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

%% Expected timing values

expected_direct_arrival_s = ...
    pd_delay + (x_pd_actual_km * 1000) / v_prop;

expected_separation_s = ...
    2 * ((L_total_km - x_pd_actual_km) * 1000) / v_prop;

expected_reflected_arrival_s = ...
    expected_direct_arrival_s + expected_separation_s;

branch_echo_path_m = ...
    abs(x_branch_actual_km - x_pd_actual_km) * 1000 + ...
    2 * L_branch_actual_km * 1000 + ...
    x_branch_actual_km * 1000;

expected_branch_echo_s = ...
    pd_delay + branch_echo_path_m / v_prop;

%% Display parameter summary

fprintf('\nCheckpoint 4 parameters loaded.\n');
fprintf('Main monitored cable length:     %.3f km\n', L_total_km);
fprintf('PD source location:              %.3f km\n', x_pd_actual_km);
fprintf('Branch connection location:      %.3f km\n', x_branch_actual_km);
fprintf('Branch length:                   %.3f km\n', L_branch_actual_km);
fprintf('Main cable sections:             %d\n', N_sections);
fprintf('Branch sections:                 %d\n', N_branch_sections);
fprintf('Section length:                  %.3f km\n', dx_km);
fprintf('Rseg:                            %.6g ohm\n', Rseg);
fprintf('Lseg:                            %.6g H\n', Lseg);
fprintf('Cseg:                            %.6g F\n', Cseg);
fprintf('Expected direct arrival:         %.3f us\n', expected_direct_arrival_s * 1e6);
fprintf('Expected branch reflection:      %.3f us\n', expected_branch_echo_s * 1e6);
fprintf('Expected direct-reflected delay: %.3f us\n', expected_separation_s * 1e6);
fprintf('Expected far-end reflection:     %.3f us\n\n', expected_reflected_arrival_s * 1e6);