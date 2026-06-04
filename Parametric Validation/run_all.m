clear; clc; close all;

projectDir = fileparts(mfilename('fullpath'));

if isempty(projectDir)
    projectDir = pwd;
end

modelsDir = fullfile(projectDir, 'Models');
resultsDir = fullfile(projectDir, 'Results');

if ~exist(modelsDir, 'dir')
    error('Models folder not found. Expected folder: %s', modelsDir);
end

if ~exist(resultsDir, 'dir')
    mkdir(resultsDir);
end

Z0 = 50;
v_prop = 1.6e8;
R_per_km = 0.1;
dx_km = 0.05;

R_observation = Z0;
R_load = 100e3;

pd_amp = 1e-3;
pd_delay = 5e-6;
pd_rise = 0.2e-6;
pd_flat = 0.8e-6;
pd_fall = 0.2e-6;

t_stop = 80e-6;
max_step = 2e-8;

locationCases = table( ...
    ["CP5_Location_PD_0p4km"; ...
     "CP5_Location_PD_0p8km"; ...
     "CP5_Location_PD_1p2km"; ...
     "CP5_Location_PD_1p6km"], ...
    [2.0; 2.0; 2.0; 2.0], ...
    [0.4; 0.8; 1.2; 1.6], ...
    'VariableNames', {'ModelName','LineLength_km','PDLocation_km'});

lengthCases = table( ...
    ["CP5_Length_L_0p5km_PD_0p2km"; ...
     "CP5_Length_L_1p0km_PD_0p4km"; ...
     "CP5_Length_L_1p5km_PD_0p6km"; ...
     "CP5_Length_L_2p0km_PD_0p8km"], ...
    [0.5; 1.0; 1.5; 2.0], ...
    [0.2; 0.4; 0.6; 0.8], ...
    'VariableNames', {'ModelName','LineLength_km','PDLocation_km'});

fprintf('\n====================================================\n');
fprintf('location sweep\n');
fprintf('====================================================\n');

[locationResults, locationWaveforms, locationLabels] = runCaseSet( ...
    locationCases, modelsDir, dx_km, Z0, v_prop, R_per_km, ...
    R_observation, R_load, ...
    pd_amp, pd_delay, pd_rise, pd_flat, pd_fall, ...
    t_stop, max_step);

disp(locationResults);

writetable(locationResults, ...
    fullfile(resultsDir, 'CP5_location_sweep_results.csv'));

plotWaveforms( ...
    locationWaveforms, locationLabels, ...
    'CP5: Location Sweep Waveforms', ...
    fullfile(resultsDir, 'CP5_location_sweep_waveforms.png'));

plotCurve( ...
    locationResults.ActualPD_km, ...
    locationResults.PercentageError, ...
    'Actual PD location [km]', ...
    'Percentage error [%]', ...
    'CP5: Location Sweep Percentage Error', ...
    fullfile(resultsDir, 'CP5_location_sweep_percentage_error.png'));

plotCurve( ...
    locationResults.ActualPD_km, ...
    locationResults.AbsoluteError_km * 1000, ...
    'Actual PD location [km]', ...
    'Absolute error [m]', ...
    'CP5: Location Sweep Absolute Error', ...
    fullfile(resultsDir, 'CP5_location_sweep_absolute_error.png'));

fprintf('\n====================================================\n');
fprintf('line-length sweep\n');
fprintf('====================================================\n');

[lengthResults, lengthWaveforms, lengthLabels] = runCaseSet( ...
    lengthCases, modelsDir, dx_km, Z0, v_prop, R_per_km, ...
    R_observation, R_load, ...
    pd_amp, pd_delay, pd_rise, pd_flat, pd_fall, ...
    t_stop, max_step);

disp(lengthResults);

writetable(lengthResults, ...
    fullfile(resultsDir, 'CP5_length_sweep_results.csv'));

plotWaveforms( ...
    lengthWaveforms, lengthLabels, ...
    'CP5: Line-Length Sweep Waveforms', ...
    fullfile(resultsDir, 'CP5_length_sweep_waveforms.png'));

plotCurve( ...
    lengthResults.LineLength_km, ...
    lengthResults.PercentageError, ...
    'Line length [km]', ...
    'Percentage error [%]', ...
    'CP5: Line-Length Sweep Percentage Error', ...
    fullfile(resultsDir, 'CP5_length_sweep_percentage_error.png'));

plotCurve( ...
    lengthResults.LineLength_km, ...
    lengthResults.AbsoluteError_km * 1000, ...
    'Line length [km]', ...
    'Absolute error [m]', ...
    'CP5: Absolute Localisation Error Against Line Length', ...
    fullfile(resultsDir, 'CP5_length_sweep_absolute_error.png'));



function [resultsTable, waveforms, labels] = runCaseSet( ...
    cases, modelsDir, dx_km, Z0, v_prop, R_per_km, ...
    R_observation, R_load, ...
    pd_amp, pd_delay, pd_rise, pd_flat, pd_fall, ...
    t_stop, max_step)

    resultsTable = table();
    waveforms = cell(height(cases), 1);
    labels = strings(height(cases), 1);

    for k = 1:height(cases)

        modelName = char(cases.ModelName(k));
        modelPath = fullfile(modelsDir, [modelName '.slx']);

        L_total_km = cases.LineLength_km(k);
        x_pd_km = cases.PDLocation_km(k);

        [row, waveform] = runSingleCase( ...
            modelName, modelPath, L_total_km, x_pd_km, dx_km, ...
            Z0, v_prop, R_per_km, ...
            R_observation, R_load, ...
            pd_amp, pd_delay, pd_rise, pd_flat, pd_fall, ...
            t_stop, max_step);

        resultsTable = [resultsTable; row]; %#ok<AGROW>
        waveforms{k} = waveform;
        labels(k) = sprintf('L = %.1f km, PD = %.1f km', L_total_km, x_pd_km);
    end
end

function [ResultRow, waveform] = runSingleCase( ...
    modelName, modelPath, L_total_km, x_pd_km, dx_km, ...
    Z0, v_prop, R_per_km, ...
    R_observation, R_load, ...
    pd_amp, pd_delay, pd_rise, pd_flat, pd_fall, ...
    t_stop, max_step)

    if ~isfile(modelPath)
        error('Model file not found: %s', modelPath);
    end

    bdclose(modelName);

    dx_m = dx_km * 1000;
    N_sections = round(L_total_km / dx_km);
    pd_index = round(x_pd_km / dx_km);
    x_pd_actual_km = pd_index * dx_km;

    if L_total_km > 2
        error('Line length must not exceed 2 km.');
    end

    if pd_index < 1 || pd_index > N_sections
        error('PD source index is outside the cable section range.');
    end

    L_per_m = Z0 / v_prop;
    C_per_m = 1 / (Z0 * v_prop);
    R_per_m = R_per_km / 1000;

    Rseg = R_per_m * dx_m;
    Lseg = L_per_m * dx_m;
    Cseg = C_per_m * dx_m;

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

    expected_direct_arrival_s = ...
        pd_delay + (x_pd_actual_km * 1000) / v_prop;

    expected_separation_s = ...
        2 * ((L_total_km - x_pd_actual_km) * 1000) / v_prop;

    expected_reflected_arrival_s = ...
        expected_direct_arrival_s + expected_separation_s;

    assignin('base', 'Rseg', Rseg);
    assignin('base', 'Lseg', Lseg);
    assignin('base', 'Cseg', Cseg);
    assignin('base', 'R_observation', R_observation);
    assignin('base', 'R_load', R_load);
    assignin('base', 'pd_pulse', pd_pulse);
    assignin('base', 't_stop', t_stop);
    assignin('base', 'max_step', max_step);

    load_system(modelPath);

    simOut = sim(modelName, ...
        'StopTime', num2str(t_stop), ...
        'ReturnWorkspaceOutputs', 'on');

    Iobs_data = getSimulationOutput(simOut);

    if isstruct(Iobs_data)
        t = Iobs_data.time;
        i_obs = squeeze(Iobs_data.signals.values);
    elseif isa(Iobs_data, 'timeseries')
        t = Iobs_data.Time;
        i_obs = squeeze(Iobs_data.Data);
    else
        error('Unsupported Iobs output format in model: %s', modelName);
    end

    t = t(:);
    i_obs = i_obs(:);

    idx_baseline = t < (0.8 * pd_delay);

    if any(idx_baseline)
        i_obs = i_obs - mean(i_obs(idx_baseline));
    else
        baseline_samples = max(5, round(0.02 * numel(i_obs)));
        i_obs = i_obs - mean(i_obs(1:baseline_samples));
    end

    i_abs = abs(i_obs);

    expected_sep = expected_reflected_arrival_s - expected_direct_arrival_s;

    direct_window_before = 1.5e-6;
    direct_window_after = min(4e-6, 0.35 * expected_sep);

    reflect_window_before = min(4e-6, 0.25 * expected_sep);
    reflect_window_after = max(4e-6, min(8e-6, 0.75 * expected_sep));

    idx_direct = t >= (expected_direct_arrival_s - direct_window_before) & ...
                 t <= (expected_direct_arrival_s + direct_window_after);

    idx_reflect = t >= (expected_reflected_arrival_s - reflect_window_before) & ...
                  t <= (expected_reflected_arrival_s + reflect_window_after);

    if ~any(idx_direct)
        error('No direct-arrival samples found for %s.', modelName);
    end

    if ~any(idx_reflect)
        error('No reflected-arrival samples found for %s.', modelName);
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

    x_est_km = L_total_km - (v_prop * measured_separation / 2) / 1000;

    abs_error_km = abs(x_est_km - x_pd_actual_km);
    pct_error = (abs_error_km / x_pd_actual_km) * 100;

    fprintf('%s | L = %.3f km | PD = %.3f km | Estimated = %.3f km | Error = %.2f %%\n', ...
        modelName, L_total_km, x_pd_actual_km, x_est_km, pct_error);

    ResultRow = table( ...
        string(modelName), ...
        L_total_km, ...
        N_sections, ...
        dx_km, ...
        x_pd_actual_km, ...
        pd_index, ...
        expected_direct_arrival_s * 1e6, ...
        expected_reflected_arrival_s * 1e6, ...
        expected_separation_s * 1e6, ...
        t_direct_measured * 1e6, ...
        t_reflect_measured * 1e6, ...
        measured_separation * 1e6, ...
        x_est_km, ...
        abs_error_km, ...
        pct_error, ...
        direct_peak_value, ...
        reflect_peak_value, ...
        'VariableNames', { ...
            'ModelName', ...
            'LineLength_km', ...
            'Sections', ...
            'SectionLength_km', ...
            'ActualPD_km', ...
            'PD_Node', ...
            'ExpectedDirectArrival_us', ...
            'ExpectedReflectedArrival_us', ...
            'ExpectedSeparation_us', ...
            'MeasuredDirectArrival_us', ...
            'MeasuredReflectedArrival_us', ...
            'MeasuredSeparation_us', ...
            'EstimatedPD_km', ...
            'AbsoluteError_km', ...
            'PercentageError', ...
            'DirectPeak_A', ...
            'ReflectedPeak_A'});

    waveform.t = t;
    waveform.i_obs = i_obs;

    close_system(modelName, 0);
end

function Iobs_data = getSimulationOutput(simOut)

    try
        Iobs_data = simOut.get('Iobs');
        return;
    catch
    end

    if evalin('base', 'exist(''Iobs'', ''var'')')
        Iobs_data = evalin('base', 'Iobs');
        return;
    end

    error('Iobs was not found in simulation output or base workspace.');
end

function plotWaveforms(waveforms, labels, figTitle, outputFile)

    figure('Name', figTitle);
    hold on;

    for k = 1:numel(waveforms)
        t = waveforms{k}.t;
        i_obs = waveforms{k}.i_obs;

        idx_plot = t >= 0 & t <= 50e-6;

        plot(t(idx_plot) * 1e6, i_obs(idx_plot), ...
            'LineWidth', 1.1, ...
            'DisplayName', char(labels(k)));
    end

    grid on;
    xlabel('Time [\mus]');
    ylabel('Observed source-end current [A]');
    title(figTitle);
    legend('Location', 'best');

    exportgraphics(gcf, outputFile, 'Resolution', 300);
end

function plotCurve(xData, yData, xLabelText, yLabelText, figTitle, outputFile)

    figure('Name', figTitle);

    plot(xData, yData, '-o', 'LineWidth', 1.2);
    grid on;

    xlabel(xLabelText);
    ylabel(yLabelText);
    title(figTitle);

    exportgraphics(gcf, outputFile, 'Resolution', 300);
end