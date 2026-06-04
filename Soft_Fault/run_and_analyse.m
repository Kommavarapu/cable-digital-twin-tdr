clear; clc; close all;

%% Load parameters

parameters;

modelName = 'Straight_SoftFault_TDR';

if ~isfile([modelName '.slx'])
    error('Model file not found. Run cp3_build_base_model.m first.');
end

%% Load model

load_system(modelName);

%% Prepare storage

n_cases = numel(R_fault_values);

results_R_fault = zeros(n_cases, 1);
results_measured_reflection_time_us = zeros(n_cases, 1);
results_measured_delay_us = zeros(n_cases, 1);
results_estimated_km = zeros(n_cases, 1);
results_abs_error_km = zeros(n_cases, 1);
results_pct_error = zeros(n_cases, 1);
results_peak = zeros(n_cases, 1);

all_t = cell(n_cases, 1);
all_i = cell(n_cases, 1);

t_launch = pulse_delay;
t_expected_reflection = expected_reflection_time_s;

% The revised 2 km model has an expected reflection near 15 us.
search_window_before = 3e-6;
search_window_after  = 8e-6;

%% Run resistance sweep

for k = 1:n_cases

    R_fault = R_fault_values(k);

    assignin('base', 'R_fault', R_fault);
    assignin('base', 'R_source', R_source);
    assignin('base', 'R_load', R_load);
    assignin('base', 'Rseg', Rseg);
    assignin('base', 'Lseg', Lseg);
    assignin('base', 'Cseg', Cseg);
    assignin('base', 'tdr_pulse', tdr_pulse);
    assignin('base', 't_stop', t_stop);
    assignin('base', 'max_step', max_step);

    simOut = sim(modelName, ...
        'StopTime', num2str(t_stop), ...
        'ReturnWorkspaceOutputs', 'on');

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

    idx_baseline = t < (0.8 * pulse_delay);

    if any(idx_baseline)
        i_obs = i_obs - mean(i_obs(idx_baseline));
    else
        baseline_samples = max(5, round(0.02 * numel(i_obs)));
        i_obs = i_obs - mean(i_obs(1:baseline_samples));
    end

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

    results_R_fault(k) = R_fault;
    results_measured_reflection_time_us(k) = t_reflection * 1e6;
    results_measured_delay_us(k) = measured_delay * 1e6;
    results_estimated_km(k) = x_est_km;
    results_abs_error_km(k) = abs_error_km;
    results_pct_error(k) = pct_error;
    results_peak(k) = reflection_peak;

    all_t{k} = t;
    all_i{k} = i_obs;

    fprintf('R_fault = %.3g ohm | Estimated location = %.3f km | Error = %.2f %% | Peak = %.6g A\n', ...
        R_fault, x_est_km, pct_error, reflection_peak);
end

%% Save result table

CP3_Result = table( ...
    results_R_fault, ...
    repmat(L_total_km, n_cases, 1), ...
    repmat(x_fault_actual_km, n_cases, 1), ...
    repmat(expected_delay_s * 1e6, n_cases, 1), ...
    repmat(expected_reflection_time_s * 1e6, n_cases, 1), ...
    results_measured_reflection_time_us, ...
    results_measured_delay_us, ...
    results_estimated_km, ...
    results_abs_error_km, ...
    results_pct_error, ...
    results_peak, ...
    'VariableNames', { ...
        'FaultResistance_ohm', ...
        'LineLength_km', ...
        'ActualFault_km', ...
        'ExpectedDelay_us', ...
        'ExpectedReflectionTime_us', ...
        'MeasuredReflectionTime_us', ...
        'MeasuredDelay_us', ...
        'EstimatedFault_km', ...
        'AbsoluteError_km', ...
        'PercentageError', ...
        'ReflectionPeak_A'});

disp(CP3_Result);

writetable(CP3_Result, 'CP3_soft_fault_results.csv');

%% Plot reflection comparison

figure('Name','Soft Fault Reflection Comparison');

hold on;

for k = 1:n_cases
    t = all_t{k};
    i_obs = all_i{k};

    idx_plot = t >= 8e-6 & t <= 30e-6;

    plot(t(idx_plot) * 1e6, i_obs(idx_plot), 'LineWidth', 1.1, ...
        'DisplayName', sprintf('R_f = %.0g \\Omega', R_fault_values(k)));
end

grid on;
xlabel('Time [\mus]');
ylabel('Observed source-end current [A]');
title('Checkpoint 3: 2 km Soft-Fault Reflection Comparison');

xline(t_expected_reflection * 1e6, ':', 'Expected reflection', ...
    'HandleVisibility', 'off');

legend('Location', 'best');

saveas(gcf, 'CP3_soft_fault_comparison.png');

%% Plot reflection magnitude against fault resistance

figure('Name',' Reflection Magnitude');

semilogx(results_R_fault, results_peak, '-o', 'LineWidth', 1.2);
grid on;

xlabel('Fault resistance [\Omega]');
ylabel('Reflection peak magnitude [A]');
title('Checkpoint 3: Reflection Magnitude vs Fault Resistance');

saveas(gcf, 'CP3_reflection_magnitude.png');

%% Print summary

fprintf('\n Soft-Fault Sweep Complete\n');
fprintf('------------------------------------------\n');
fprintf('Total line length:        %.3f km\n', L_total_km);
fprintf('Fault location:           %.3f km\n', x_fault_actual_km);
fprintf('Expected TDR delay:       %.3f us\n', expected_delay_s * 1e6);
fprintf('Expected reflection time: %.3f us\n', expected_reflection_time_s * 1e6);

fprintf('\nSaved files:\n');
fprintf('  CP3_soft_fault_results.csv\n');
fprintf('  CP3_soft_fault_comparison.png\n');
fprintf('  CP3_reflection_magnitude.png\n');