clear; clc; close all;

%% Load parameters and model

cp4_parameters;

modelName = 'CP4_Branched_PD_Source';

if ~isfile([modelName '.slx'])
    error('Model file not found. Run the CP4 model build file first.');
end

load_system(modelName);

%% Run simulation

simOut = sim(modelName, ...
    'StopTime', num2str(t_stop), ...
    'ReturnWorkspaceOutputs', 'on');

%% Extract observed current signal

try
    Iobs_data = simOut.get('Iobs');
catch
    error('Iobs was not found in the simulation output.');
end

if isstruct(Iobs_data)
    t = Iobs_data.time;
    i_obs = squeeze(Iobs_data.signals.values);
elseif isa(Iobs_data, 'timeseries')
    t = Iobs_data.Time;
    i_obs = squeeze(Iobs_data.Data);
else
    error('Unsupported Iobs format. Use StructureWithTime or timeseries.');
end

t = t(:);
i_obs = i_obs(:);

%% Baseline correction

idx_baseline = t < (0.8 * pd_delay);

if any(idx_baseline)
    i_obs = i_obs - mean(i_obs(idx_baseline));
else
    baseline_samples = max(5, round(0.02 * numel(i_obs)));
    i_obs = i_obs - mean(i_obs(1:baseline_samples));
end

i_abs = abs(i_obs);

%% Arrival search windows

t_direct_expected = expected_direct_arrival_s;
t_branch_expected = expected_branch_echo_s;
t_reflected_expected = expected_reflected_arrival_s;

direct_window_before = 2e-6;
direct_window_after  = 5e-6;

branch_window_before = 3e-6;
branch_window_after  = 5e-6;

% This wider far-end window is used to show how the simple peak-picking
% method can select a later dominant reflected component in a branched line.
reflect_window_before = 1.5e-6;
reflect_window_after  = 8e-6;

idx_direct = t >= (t_direct_expected - direct_window_before) & ...
             t <= (t_direct_expected + direct_window_after);

idx_branch = t >= (t_branch_expected - branch_window_before) & ...
             t <= (t_branch_expected + branch_window_after);

idx_reflect = t >= (t_reflected_expected - reflect_window_before) & ...
              t <= (t_reflected_expected + reflect_window_after);

if ~any(idx_direct)
    error('No samples found in the direct-arrival search window.');
end

if ~any(idx_branch)
    error('No samples found in the branch-reflection search window.');
end

if ~any(idx_reflect)
    error('No samples found in the far-end reflection search window.');
end

%% Peak detection

[direct_peak_value, direct_local_idx] = max(i_abs(idx_direct));
direct_indices = find(idx_direct);
idx_direct_peak = direct_indices(direct_local_idx);

[branch_peak_value, branch_local_idx] = max(i_abs(idx_branch));
branch_indices = find(idx_branch);
idx_branch_peak = branch_indices(branch_local_idx);

[reflect_peak_value, reflect_local_idx] = max(i_abs(idx_reflect));
reflect_indices = find(idx_reflect);
idx_reflect_peak = reflect_indices(reflect_local_idx);

t_direct_measured = t(idx_direct_peak);
t_branch_measured = t(idx_branch_peak);
t_reflect_measured = t(idx_reflect_peak);

measured_separation = t_reflect_measured - t_direct_measured;

%% PD location estimate

x_est_km = L_total_km - (v_prop * measured_separation / 2) / 1000;

abs_error_km = abs(x_est_km - x_pd_actual_km);
pct_error = (abs_error_km / x_pd_actual_km) * 100;

%% Save results

CP4_Result = table( ...
    L_total_km, ...
    x_pd_actual_km, ...
    x_branch_actual_km, ...
    L_branch_actual_km, ...
    expected_direct_arrival_s * 1e6, ...
    expected_branch_echo_s * 1e6, ...
    expected_reflected_arrival_s * 1e6, ...
    expected_separation_s * 1e6, ...
    t_direct_measured * 1e6, ...
    t_branch_measured * 1e6, ...
    t_reflect_measured * 1e6, ...
    measured_separation * 1e6, ...
    x_est_km, ...
    abs_error_km, ...
    pct_error, ...
    direct_peak_value, ...
    branch_peak_value, ...
    reflect_peak_value, ...
    'VariableNames', { ...
        'MainLineLength_km', ...
        'ActualPD_km', ...
        'BranchLocation_km', ...
        'BranchLength_km', ...
        'ExpectedDirectArrival_us', ...
        'ExpectedBranchEcho_us', ...
        'ExpectedFarEndReflection_us', ...
        'ExpectedDirectFarEndSeparation_us', ...
        'MeasuredDirectArrival_us', ...
        'MeasuredBranchEcho_us', ...
        'MeasuredFarEndReflection_us', ...
        'MeasuredDirectFarEndSeparation_us', ...
        'EstimatedPD_km', ...
        'AbsoluteError_km', ...
        'PercentageError', ...
        'DirectPeak_A', ...
        'BranchPeak_A', ...
        'FarEndReflectionPeak_A'});

disp(CP4_Result);

writetable(CP4_Result, 'CP4_branched_PD_result.csv');

%% Plot waveform

figure('Name','Checkpoint 4 - Branched PD Source Localisation');

plot(t * 1e6, i_obs, 'LineWidth', 1.1);
grid on;

xlabel('Time [\mus]');
ylabel('Observed source-end current [A]');
title('Checkpoint 4: 2 km Branched PD Source Localisation');

xline(t_direct_expected * 1e6, ':', 'Expected direct arrival');
xline(t_branch_expected * 1e6, ':', 'Expected branch reflection');
xline(t_reflected_expected * 1e6, ':', 'Expected far-end reflection');

xline(t_direct_measured * 1e6, '--', 'Measured direct arrival');
xline(t_branch_measured * 1e6, '--', 'Measured branch reflection');
xline(t_reflect_measured * 1e6, '--', 'Measured far-end reflection');

legend('I_{obs}', ...
    'Expected direct arrival', ...
    'Expected branch reflection', ...
    'Expected far-end reflection', ...
    'Measured direct arrival', ...
    'Measured branch reflection', ...
    'Measured far-end reflection', ...
    'Location', 'best');

xlim([0, 50]);

exportgraphics(gcf, 'CP4_branched_PD_waveform.png', 'Resolution', 300);

%% Print summary

fprintf('\n Branched PD Source Localisation Result\n');
fprintf('---------------------------------------------------\n');
fprintf('Main monitored cable length:      %.3f km\n', L_total_km);
fprintf('Actual PD location:               %.3f km\n', x_pd_actual_km);
fprintf('Branch location:                  %.3f km\n', x_branch_actual_km);
fprintf('Branch length:                    %.3f km\n', L_branch_actual_km);
fprintf('Expected direct arrival:          %.3f us\n', expected_direct_arrival_s * 1e6);
fprintf('Expected branch reflection:       %.3f us\n', expected_branch_echo_s * 1e6);
fprintf('Expected far-end reflection:      %.3f us\n', expected_reflected_arrival_s * 1e6);
fprintf('Measured direct arrival:          %.3f us\n', t_direct_measured * 1e6);
fprintf('Measured branch reflection:       %.3f us\n', t_branch_measured * 1e6);
fprintf('Measured far-end reflection:      %.3f us\n', t_reflect_measured * 1e6);
fprintf('Measured direct-far separation:   %.3f us\n', measured_separation * 1e6);
fprintf('Estimated PD location:            %.3f km\n', x_est_km);
fprintf('Absolute error:                   %.3f km\n', abs_error_km);
fprintf('Percentage error:                 %.2f %%\n', pct_error);
fprintf('Direct peak magnitude:            %.6g A\n', direct_peak_value);
fprintf('Branch reflection peak magnitude: %.6g A\n', branch_peak_value);
fprintf('Far-end reflection peak magnitude: %.6g A\n', reflect_peak_value);

fprintf('\nSaved files:\n');
fprintf('  CP4_branched_PD_result.csv\n');
fprintf('  CP4_branched_PD_waveform.png\n');