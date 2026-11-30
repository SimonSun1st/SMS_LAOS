function report=SMS_LAOS_app_test_export_paths(outputFolder)
% Exercise Windows filename budgets and actual MAT export through local staging.
% Windows syntax is checked on every platform. Only native Windows runs verify
% the Windows filesystem itself; long-path exports on other systems are a regression check.
root=fileparts(fileparts(mfilename('fullpath')));
addpath(fullfile(root,'core'),fullfile(root,'modules','ft','core'), ...
    fullfile(root,'modules','ft','app'),fullfile(root,'modules','spp'), ...
    fullfile(root,'modules','spp','legacy'),fullfile(root,'modules','spp','app'));
if nargin<1,outputFolder=tempname;end
assert(~isfolder(outputFolder),'Choose a new test folder.');mkdir(outputFolder);
check_windows_names();
sourceFolder=fullfile(outputFolder,'sources');mkdir(sourceFolder);
name=['path_regression_' repmat('long_name_',1,11) 'A.dat'];
fixture=fullfile(sourceFolder,name);t=(0:1/200:16)';phase=2*pi*.7*t;
writematrix([t .1*sin(phase) 100*sin(phase)+20*cos(phase)+3*sin(3*phase)],fixture,'Delimiter','tab');
original=read_bytes(fixture);beforeNames=string({dir(sourceFolder).name});
o=SMS_LAOS_app_FT_SD_defaults();o.fast_mode=true;o.strain_is_percent=false;
input=struct('StrainUnit','decimal');
R=SMS_LAOS_app_analyze_FT_SD(fixture,o,input);
P=SMS_LAOS_app_preview(fixture,input);
SP=SMS_LAOS_app_SPP_analyze_v5(fixture,'StrainUnit','decimal','MakePlots',false,'Verbose',false, ...
    'PointsPerCycle',101,'AssessWindowSensitivity',false,'AssessSmoothingSensitivity',false,'StoreRaw',false);
d=dir(fixture);sig=struct('Exists',true,'Bytes',d.bytes,'ModifiedDatenum',d.datenum,'Method','file-size-and-mtime');
e=struct('Path',fixture,'Name',name,'Preview',P,'PreviewError','','FTDone',true,'StressDone',true);
f=struct('Path',fixture,'Name',name,'Status','ok','Result',R,'Error','','Options',o,'SourceSignature',sig,'StaleReason','');
s=f;s.Result=SP;s.Options=SP.settings;

% A deep target exercises publication while the MAT writer uses a local path.
parent=fullfile(outputFolder,'outputs');
limit=265;if ispc,limit=150;end
while strlength(string(parent))<limit,parent=fullfile(parent,'Acquired samples with spaces 123456');end
mkdir(parent);out=fullfile(parent,'native_stress');
stagePaths={};stopWhenStaged=false;
M=SMS_LAOS_app_export_SD(f,out,struct('fast_mode',false,'save_curve_csv',true),[],@observe);
assert(~isempty(stagePaths),'Did not observe the local MAT stage.');
assert(all(cellfun(@(p)~isfolder(p),stagePaths)),'A completed export retained its scratch directory.');
F=load(fullfile(out,M.entries.matFile));assert(isequaln(F.R,R),'Published stress MAT differs from its source result.');
assert(strcmp(M.entries.matFile,'001_SD.mat') && strcmp(M.entries.sourceName,name));
assert(isfile(fullfile(out,M.entries.plotFIG)) && isfile(fullfile(out,M.summaryExcel)));
fig=openfig(fullfile(out,M.entries.plotFIG),'new','invisible');delete(fig);
check_manifests(out);

% The complete coordinator uses the final target when planning every method.
opts=struct('Methods',struct('FT',true,'Stress',true,'SPP',true),'IncludeWaveforms',true, ...
    'IncludeLissajous',true,'SDOptions',struct('fast_mode',true,'save_curve_csv',true), ...
    'Lissajous',struct('AxisScale','both','CycleMode','last_n','LastNCycles',1, ...
    'IncludeStressStrain',true,'IncludeStressRate',false,'IncludeElasticStrain',true,'IncludeViscousRate',true, ...
    'FormatPNG',true,'FormatPDF',false,'FormatFIG',false));
out=fullfile(parent,'combined');M=SMS_LAOS_app_export_results(e,f,f,s,out,opts);
ftMat=string(M.modules.FT.files);ftMat=ftMat(endsWith(ftMat,'.mat'));assert(isscalar(ftMat));
F=load(fullfile(out,'FT_LAOS',ftMat));assert(isequaln(F.R,R));
F=load(fullfile(out,'Stress_decomposition',M.modules.Stress.entries.matFile));assert(isequaln(F.R,R));
F=load(fullfile(out,'SPP',M.modules.SPP.entries.matFile));assert(isequaln(F.R,SP));
assert(numel(M.modules.Lissajous.entries.figures)==6);
check_manifests(out);

% Cancel after a real MAT write and ensure the local scratch directory goes away.
out=fullfile(parent,'cancelled');stopWhenStaged=true;stagePaths={};
expect_error(@()SMS_LAOS_app_export_SD(f,out,struct('fast_mode',true,'save_curve_csv',true),[],@observe),'Test:Cancel');
assert(~isempty(stagePaths) && all(cellfun(@(p)~isfolder(p),stagePaths)),'Cancelled export retained a scratch directory.');
if isfolder(out),remaining=dir(out);assert(~any(~ismember({remaining.name},{'.','..'})));end
assert(isequal(original,read_bytes(fixture)) && isequal(beforeNames,string({dir(sourceFolder).name})),'Source data or directory was modified.');
report=struct('Passed',true,'OutputFolder',outputFolder,'MATLAB',version,'WindowsFilesystemTested',ispc);

    function observe(~,message)
        if ~contains(message,'Writing selected CSV') && ~contains(message,'Writing curve CSV'),return;end
        % Match only this generated fixture among system temporary directories.
        candidates=dir(fullfile(tempdir,'tp*'));candidates=candidates([candidates.isdir]);
        for k=1:numel(candidates)
            candidate=fullfile(candidates(k).folder,candidates(k).name);
            if startsWith(string(candidate),string(outputFolder)),continue;end
            matches=dir(fullfile(candidate,'001_*.mat'));
            if isempty(matches),continue;end
            try,saved=load(fullfile(matches(1).folder,matches(1).name),'R');catch,continue;end
            if ~isfield(saved,'R') || ~strcmp(saved.R.source.path,fixture),continue;end
            assert(~startsWith(string(candidate),string(parent)),'MAT was written beneath the selected output parent.');
            assert(isequaln(saved.R,R),'Staged MAT could not be reopened with the exact result.');
            stagePaths=unique([stagePaths,{candidate}],'stable');
        end
        assert(~isempty(stagePaths),'Expected a readable MAT in the local staging directory.');
        if stopWhenStaged,error('Test:Cancel','Cancel after writing MAT.');end
    end
end

function check_windows_names()
folder=['C:\Measurements\Archive\' repmat('dataset_',1,17) '\Stress_decomposition'];
stage='C:\Temp\tp01234567_0123_4567_8901_012345678901';
templates={'%s.mat','SMS_LAOS_CurveCSV\%s_curves.csv','SMS_LAOS_Plots\%s.fig'};
stem=['path_regression_' repmat('long_name_',1,10)];
a=SMS_LAOS_app_export_basename(1,stem,{stage,folder},templates);
b=SMS_LAOS_app_export_basename(2,stem,{stage,folder},templates);
assert(startsWith(a,'001_') && startsWith(b,'002_') && ~strcmp(a,b));
assert(numel(a)<numel(['001_' stem]),'Long Windows output name was not shortened.');
for target={stage,folder}
    names=cellfun(@(t)strrep(t,'%s',a),templates,'UniformOutput',false);
    SMS_LAOS_app_check_export_paths(target{1},names);
    assert(all(cellfun(@(n)numel([target{1} '\' n])<=259,names)));
end
unc=['\\server\share\试验目录\' repmat('experiment_',1,13)];
c=SMS_LAOS_app_export_basename(1000,stem,{unc},templates);
assert(startsWith(c,'1000_'));
SMS_LAOS_app_check_export_paths(unc,cellfun(@(t)strrep(t,'%s',c),templates,'UniformOutput',false));
short=SMS_LAOS_app_export_basename(7,'short_stem',{'C:\out'},templates);
assert(strcmp(short,'007_short_stem'));
assert(strcmp(SMS_LAOS_app_export_basename(7,'',{'C:\out'},templates),'007'));
boundary=['C:\' repmat('x',1,242)];
assert(SMS_LAOS_app_check_export_paths(boundary,{'manifest.json'})==0);
tooLong=['C:\' repmat('x',1,252)];
expect_error(@()SMS_LAOS_app_export_basename(1,stem,{tooLong},templates),'SMSLAOS:ExportPathTooLong');
expect_error(@()SMS_LAOS_app_check_export_paths(tooLong,{'manifest.json'}),'SMSLAOS:ExportPathTooLong');
end

function check_manifests(folder)
jsons=dir(fullfile(folder,'**','manifest.json'));
for k=1:numel(jsons)
    file=fullfile(jsons(k).folder,jsons(k).name);value=jsondecode(fileread(file));
    assert(strcmp(value.outputFolder,jsons(k).folder),'Manifest still points to staging.');
    if isfield(value,'files')
        paths=string(value.files);
        assert(all(arrayfun(@(p)isfile(fullfile(value.outputFolder,p)),paths)),'A manifest points to a missing file.');
    end
end
if ispc
    files=dir(fullfile(folder,'**','*'));files=files(~[files.isdir]);
    assert(all(arrayfun(@(p)numel(fullfile(p.folder,p.name))<=259,files)));
end
end
function bytes=read_bytes(file)
fid=fopen(file,'rb');assert(fid>=0);cleanup=onCleanup(@()fclose(fid)); %#ok<NASGU>
bytes=fread(fid,Inf,'*uint8');
end
function expect_error(fn,id)
try,fn();catch ME,assert(strcmp(ME.identifier,id),'%s',ME.message);return;end
error('Test:ExpectedFailure','Expected %s',id);
end
