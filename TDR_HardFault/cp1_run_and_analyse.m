clear; clc; close all;

%% Load parameters

cp1_parameters;

modelName = 'CP1_Straight_ActiveTDR';

if ~isfile([modelName '.slx'])
    error('Model file not found. Run cp1_build_base_model.m first.');
end

%% Run Simulink model

load_system(modelName);

simOut = sim(modelName, ...
    'StopTime', num2str(t_stop), ...
    'ReturnWorkspaceOutputs', 'on');

%% Extract observed current

try
    Iobs_data = simOut.get('Iobs');
catch
    error('Iobs was not found in the simulation output. Check the To Workspace block name.');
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

%% Remove small baseline offset

idx_baseline = t < (0.8 * pulse_delay);

if any(idx_baseline)
    i_obs = i_obs - mean(i_obs(idx_baseline));
else
    baseline_samples = max(5, round(0.02 * numel(i_obs)));
    i_obs = i_obs - mean(i_obs(1:baseline_samples));
end

%% Reflection detection

t_launch = pulse_delay;
t_expected_reflection = expected_reflection_time_s;

search_window_before = 3e-6;
search_window_after  = 8e-6;

idx_search = t >= (t_expected_reflection - search_window_before) & ...
             t <= (t_expected_reflection + search_window_after);

if ~any(idx_search)
    error('No samples found in the reflection search window.');
end

i_abs = abs(i_obs);

[reflection_peak, local_idx] = max(i_abs(idx_search));
search_indices = find(idx_search);
idx_reflection = search_indices(local_idx);

t_reflection = t(idx_reflection);
measured_delay = t_reflection - t_launch;

x_est_km = (v_prop * measured_delay / 2) / 1000;

abs_error_km = abs(x_est_km - x_fault_actual_km);
pct_error = (abs_error_km / x_fault_actual_km) * 100;

%% Save results table

CP1_Result = table( ...
    L_total_km, ...
    x_fault_actual_km, ...
    expected_delay_s * 1e6, ...
    t_reflection * 1e6, ...
    measured_delay * 1e6, ...
    x_est_km, ...
    abs_error_km, ...
    pct_error, ...
    reflection_peak, ...
    'VariableNames', { ...
        'LineLength_km', ...
        'ActualFault_km', ...
        'ExpectedDelay_us', ...
        'MeasuredReflectionTime_us', ...
        'MeasuredDelay_us', ...
        'EstimatedFault_km', ...
        'AbsoluteError_km', ...
        'PercentageError', ...
        'ReflectionPeak_A'});

disp(CP1_Result);

writetable(CP1_Result, 'CP1_distance_estimate.csv');

%% Plot waveform

figure('Name','Checkpoint 1 - 2 km Active TDR Hard Fault');

plot(t * 1e6, i_obs, 'LineWidth', 1.1);
grid on;

xlabel('Time [\mus]');
ylabel('Observed source-end current [A]');
title('2 km Active TDR Hard-Fault Localisation');

xline(t_launch * 1e6, '--', 'Launch pulse');
xline(t_expected_reflection * 1e6, ':', 'Expected reflection');
xline(t_reflection * 1e6, '--', 'Measured reflection');

legend('I_{obs}', ...
    'Launch pulse', ...
    'Expected reflection', ...
    'Measured reflection', ...
    'Location', 'best');

xlim([0, 50]);

saveas(gcf, 'CP1_TDR_waveform.png');

%% Print summary

fprintf('\nActive TDR Result\n');
fprintf('------------------------------------------\n');
fprintf('Total line length:        %.3f km\n', L_total_km);
fprintf('Actual fault location:    %.3f km\n', x_fault_actual_km);
fprintf('Expected TDR delay:       %.3f us\n', expected_delay_s * 1e6);
fprintf('Expected reflection time: %.3f us\n', expected_reflection_time_s * 1e6);
fprintf('Measured reflection time: %.3f us\n', t_reflection * 1e6);
fprintf('Measured delay:           %.3f us\n', measured_delay * 1e6);
fprintf('Estimated fault location: %.3f km\n', x_est_km);
fprintf('Absolute error:           %.3f km\n', abs_error_km);
fprintf('Percentage error:         %.2f %%\n', pct_error);
fprintf('Peak magnitude used:      %.6g A\n', reflection_peak);

fprintf('\nSaved files:\n');
fprintf('  CP1_distance_estimate.csv\n');
fprintf('  CP1_TDR_waveform.png\n');