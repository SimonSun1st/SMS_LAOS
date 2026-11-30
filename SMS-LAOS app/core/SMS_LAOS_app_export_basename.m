function base=SMS_LAOS_app_export_basename(index,stem,folders,templates)
% Retain the row identity when a long Windows destination needs shorter names.
% Callers provide a sanitised stem and templates containing one literal %s.
if isempty(stem)
    base=sprintf('%03d',index);
    for k=1:numel(folders)
        SMS_LAOS_app_check_export_paths(folders{k},strrep(templates,'%s',base));
    end
    return
end
prefix=sprintf('%03d_',index);
available=numel(stem);
fixed=strrep(templates,'%s',prefix);
for k=1:numel(folders)
    available=min(available,SMS_LAOS_app_check_export_paths(folders{k},fixed));
end
if available<1
    error('SMSLAOS:ExportPathTooLong', ...
        'The export folder leaves too little room for filenames on Windows. Choose a shorter output folder and export again.');
end
base=[prefix stem(1:available)];
end
