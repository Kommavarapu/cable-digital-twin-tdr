clear; clc; close all;

%% Load parameters

cp2_parameters;

modelName = 'CP2_Straight_PD_Source';

if ~isfile([modelName '.slx'])
    error('Model file not found. Check that CP2_Straight_PD_Source.slx is in the current folder.');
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

idx_baseline = t < (0.8 * pd_delay);

if any(idx_baseline)
    i_obs = i_obs - mean(i_obs(idx_baseline));
else
    baseline_samples = max(5, round(0.02 * numel(i_obs)));
    i_obs = i_obs - mean(i_obs(1:baseline_samples));
end

i_abs = abs(i_obs);

%% Direct and reflected arrival detection

t_direct_expected = expected_direct_arrival_s;
t_reflected_expected = expected_reflected_arrival_s;

% Tight windows are used because the revised 2 km model has short timing.
direct_window_before = 2e-6;
direct_window_after  = 5e-6;

reflect_window_before = 4e-6;
reflect_window_after  = 8e-6;

idx_direct = t >= (t_direct_expected - direct_window_before) & ...
             t <= (t_direct_expected + direct_window_after);

idx_reflect = t >= (t_reflected_expected - reflect_window_before) & ...
              t <= (t_reflected_expected + reflect_window_after);

if ~any(idx_direct)
    error('No samples found in the direct arrival search window.');
end

if ~any(idx_reflect)
    error('No samples found in the reflected arrival search window.');
end

[direct_peak_value, direct_local_idx] = max(i_abs(idx_direct));
direct_indices = find(idx_direct);
idx_direct_peak = direct_indices(direct_local_idx);

[reflect_peak_value, reflect_local_idx] = max(i_abs(idx_reflect));
reflect_indices = find(idx_reflect);
idx_reflect_peak = reflect_indices(reflect_local_idx);

t_direct_measured = t(idx_direct_peak);
t_reflect_measured = t(idx_reflect_peak);

measured_separation = t_reflect_measured - t_direct_measured;

%% PD location estimate

x_est_km = L_total_km - (v_prop * measured_separation / 2) / 1000;

abs_error_km = abs(x_est_km - x_pd_actual_km);
pct_error = (abs_error_km / x_pd_actual_km) * 100;

%% Save results table

CP2_Result = table( ...
    L_total_km, ...
    x_pd_actual_km, ...
    expected_direct_arrival_s * 1e6, ...
    expected_separation_s * 1e6, ...
    expected_reflected_arrival_s * 1e6, ...
    t_direct_measured * 1e6, ...
    t_reflect_measured * 1e6, ...
    measured_separation * 1e6, ...
    x_est_km, ...
    abs_error_km, ...
    pct_error, ...
    direct_peak_value, ...
    reflect_peak_value, ...
    'VariableNames', { ...
        'LineLength_km', ...
        'ActualPD_km', ...
        'ExpectedDirectArrival_us', ...
        'ExpectedSeparation_us', ...
        'ExpectedReflectedArrival_us', ...
        'MeasuredDirectArrival_us', ...
        'MeasuredReflectedArrival_us', ...
        'MeasuredSeparation_us', ...
        'EstimatedPD_km', ...
        'AbsoluteError_km', ...
        'PercentageError', ...
        'DirectPeak_A', ...
        'ReflectedPeak_A'});

disp(CP2_Result);

writetable(CP2_Result, 'CP2_distance_estimate.csv');

%% Plot waveform

figure('Name','Checkpoint 2 - 2 km PD Source Localisation');

plot(t * 1e6, i_obs, 'LineWidth', 1.1);
grid on;

xlabel('Time [\mus]');
ylabel('Observed source-end current [A]');
title('2 km PD Impulse Source Localisation');

xline(t_direct_expected * 1e6, ':', 'Expected direct arrival');
xline(t_reflected_expected * 1e6, ':', 'Expected reflected arrival');

xline(t_direct_measured * 1e6, '--', 'Measured direct arrival');
xline(t_reflect_measured * 1e6, '--', 'Measured reflected arrival');

legend('I_{obs}', ...
    'Expected direct arrival', ...
    'Expected reflected arrival', ...
    'Measured direct arrival', ...
    'Measured reflected arrival', ...
    'Location', 'best');

xlim([0, 50]);

saveas(gcf, 'CP2_PD_TDR_waveform.png');

%% Print summary

fprintf('\n PD Source Localisation Result\n');
fprintf('------------------------------------------\n');
fprintf('Total line length:             %.3f km\n', L_total_km);
fprintf('Actual PD location:            %.3f km\n', x_pd_actual_km);
fprintf('Expected direct arrival:       %.3f us\n', expected_direct_arrival_s * 1e6);
fprintf('Expected reflected arrival:    %.3f us\n', expected_reflected_arrival_s * 1e6);
fprintf('Expected separation:           %.3f us\n', expected_separation_s * 1e6);
fprintf('Measured direct arrival:       %.3f us\n', t_direct_measured * 1e6);
fprintf('Measured reflected arrival:    %.3f us\n', t_reflect_measured * 1e6);
fprintf('Measured separation:           %.3f us\n', measured_separation * 1e6);
fprintf('Estimated PD location:         %.3f km\n', x_est_km);
fprintf('Absolute error:                %.3f km\n', abs_error_km);
fprintf('Percentage error:              %.2f %%\n', pct_error);
fprintf('Direct peak magnitude:         %.6g A\n', direct_peak_value);
fprintf('Reflected peak magnitude:      %.6g A\n', reflect_peak_value);

fprintf('\nSaved files:\n');
fprintf('  CP2_distance_estimate.csv\n');
fprintf('  CP2_PD_TDR_waveform.png\n');