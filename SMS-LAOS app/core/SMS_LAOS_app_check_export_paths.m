function remaining=SMS_LAOS_app_check_export_paths(folder,relativeFiles)
% Guard paths used by Windows writers, including HDF5-backed MAT files.
% Recognise Windows paths on every host so the policy can be regression-tested.
% The return value is the remaining filename space for the longest path.
folder=char(folder);
remaining=Inf;
if ~ispc && isempty(regexp(folder,'^[A-Za-z]:[\\/]|^[\\/]{2}','once')),return;end
folder=regexprep(folder,'[\\/]+$','');
for k=1:numel(relativeFiles)
    path=[folder filesep char(relativeFiles{k})];
    remaining=min(remaining,259-numel(path));
    if remaining<0
        error('SMSLAOS:ExportPathTooLong', ...
            'The export path exceeds 259 characters on Windows. Choose a shorter output folder and export again. Path: %s',path);
    end
end
end
