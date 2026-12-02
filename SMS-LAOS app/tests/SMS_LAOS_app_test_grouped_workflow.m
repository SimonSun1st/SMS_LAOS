function report=SMS_LAOS_app_test_grouped_workflow(outputFolder)
% Verify grouped navigation and independently selected exports with synthetic data.
root=fileparts(fileparts(mfilename('fullpath')));addpath(root);
if nargin<1||isempty(outputFolder),outputFolder=tempname;end
assert(~isfolder(outputFolder),'Choose a new report folder.');mkdir(outputFolder);
input=fullfile(outputFolder,'synthetic.dat');
t=(0:5999)'/256;g=.2*sin(pi*t);stress=15000*g+700*cos(pi*t)+65*sin(3*pi*t);
writematrix([t g stress],input,'Delimiter','tab');
app=SMS_LAOS_app('Visible','off');cleanup=onCleanup(@()delete(app)); %#ok<NASGU>
c=app.Controls;

% Main groups follow the workflow; FT and SD retain distinct child pages.
assert(isequal({app.Tabs.Children.Title},{'Data & units','FT + SD','Lissajous','SPP','Export'}), ...
    'Main tabs must follow Data, FT + SD, Lissajous, SPP, Export.');
assert(isequal(c.FTTab.Parent,c.FTSDTabs)&&isequal(c.StressTab.Parent,c.FTSDTabs));
assert(isequal({c.FTSDTabs.Children.Title},{'FT-LAOS','Stress decomposition'}));
app.selectPage('StressTab');assert(isequal(app.Tabs.SelectedTab,c.FTSDTab)&&isequal(c.FTSDTabs.SelectedTab,c.StressTab));
app.selectPage('FTTab');assert(isequal(app.Tabs.SelectedTab,c.FTSDTab)&&isequal(c.FTSDTabs.SelectedTab,c.FTTab));
for name={'ExportFTSD','ExportFT','ExportSD','ExportLissajous','ExportSPP'}
    assert(under(c.(name{1}),c.ExportTab),'Grouped export control is outside Export.');
end
assert(strcmp(c.ExportScope.Visible,'off'),'The old scope menu should not duplicate the grouped choices.');

app.setStrainUnit('decimal');app.addFiles(input);
app.FT.applySettings(struct('remove_first_cycles',2));
app.SD.applySettings(struct('cycle_selection_mode','last_n_cycles','last_n_cycles',4));
app.SPP.applySettings(struct('AnalysisMode','average','AveragingPolicy','manual','SelectionMode','average', ...
    'TrimCycles',[1 1],'PointsPerCycle',201,'AssessWindowSensitivity',false,'AssessSmoothingSensitivity',false));
c.ExportMode.Value='fast';c.ExportCurves.Value=true;c.ExportWaveforms.Value=false;
c.IncludeStressStrain.Value=true;c.IncludeStressRate.Value=false;
c.IncludeElasticStrain.Value=true;c.IncludeViscousRate.Value=true;
c.PNG.Value=false;c.PDF.Value=false;c.FIG.Value=true;
c.AxisScale.Value='normalised';c.CycleMode.Value='all';
groups(false,true,false);
reject(@()app.exportSelected(fullfile(outputFolder,'pending_components')), ...
    fullfile(outputFolder,'pending_components'),'MergedLAOS:LissajousSD');
assert(isempty(app.SD.Entries(1).Result),'Export unexpectedly ran Stress decomposition.');

app.setMethods(struct('FT',true,'Stress',true,'SPP',true));app.analyze('all');
for module={app.FT,app.SD,app.SPP}
    assert(ismember(module{1}.Entries(1).Status,{'ok','warning'}),'Synthetic analysis failed.');
end
Rft=app.FT.Entries(1).Result;Rsd=app.SD.Entries(1).Result;Rsp=app.SPP.Entries(1).Result;
assert(Rft.n_cycles_used~=Rsd.n_cycles_used,'FT and SD lost their independent cycle selections.');
app.setMethods(struct('FT',false,'Stress',false,'SPP',false));

% The preview uses the current SD window even when its analysis switch is off.
app.selectPage('LissajousTab');view=app.Lissajous;
assert(isequal(view.Lines.Total.XData(:),100*Rsd.strain(:))&&isequal(view.Lines.Total.YData(:),Rsd.stress(:)));
assert(isequal(view.Lines.Elastic.YData(:),Rsd.stress_elastic(:)));
assert(isequal(view.Lines.Viscous.XData(:),Rsd.gammadot(:))&&isequal(view.Lines.Viscous.YData(:),Rsd.stress_viscous(:)));
view.Controls.AxisScale.Value='normalised';view.Controls.AxisScale.ValueChangedFcn(view.Controls.AxisScale,[]);
near(view.Lines.Total.XData(:),Rsd.strain(:)/max(abs(Rsd.strain)));
near(view.Lines.Elastic.YData(:),Rsd.stress_elastic(:)/max(abs(Rsd.stress)));
near(view.Lines.Viscous.YData(:),Rsd.stress_viscous(:)/max(abs(Rsd.stress)));
near(view.Lines.Viscous.XData(:),Rsd.gammadot(:)/max(abs(Rsd.gammadot)));

% Each export group is independent of the analysis checkboxes and other groups.
groups(true,false,false);c.ExportFT.Value=true;c.ExportSD.Value=false;
M=app.exportSelected(fullfile(outputFolder,'ft_only'));counts(M,[1 0 0]);
assert(exactResult(fullfile(outputFolder,'ft_only','FT_LAOS'),Rft));
assert(~isfield(M.modules,'Stress')&&~isfield(M.modules,'SPP')&&~isfield(M.modules,'Lissajous'));
c.ExportFT.Value=false;c.ExportSD.Value=true;
M=app.exportSelected(fullfile(outputFolder,'sd_only'));counts(M,[0 1 0]);
assert(exactResult(fullfile(outputFolder,'sd_only','Stress_decomposition'),Rsd));
assert(~isfield(M.modules,'FT')&&~isfield(M.modules,'SPP')&&~isfield(M.modules,'Lissajous'));
groups(false,false,true);c.ExportFT.Value=true;c.ExportSD.Value=true;
M=app.exportSelected(fullfile(outputFolder,'spp_only'));counts(M,[0 0 1]);
assert(exactResult(fullfile(outputFolder,'spp_only','SPP'),Rsp));
assert(~isfield(M.modules,'FT')&&~isfield(M.modules,'Stress')&&~isfield(M.modules,'Lissajous'));
groups(false,true,false);
M=app.exportSelected(fullfile(outputFolder,'lissajous_only'));
assert(M.matchedCount==1&&numel(dir(fullfile(outputFolder,'lissajous_only','*.fig')))==3);
assert(~isfolder(fullfile(outputFolder,'lissajous_only','FT_LAOS'))&&~isfolder(fullfile(outputFolder,'lissajous_only','SPP')));
groups(true,true,true);
M=app.exportSelected(fullfile(outputFolder,'all_groups'));counts(M,[1 1 1]);
assert(M.modules.Lissajous.matchedCount==1&&numel(dir(fullfile(outputFolder,'all_groups','Lissajous','*.fig')))==3);
assert(exactResult(fullfile(outputFolder,'all_groups','FT_LAOS'),Rft));
assert(exactResult(fullfile(outputFolder,'all_groups','Stress_decomposition'),Rsd));
assert(exactResult(fullfile(outputFolder,'all_groups','SPP'),Rsp));
assert(isequaln(Rft,app.FT.Entries(1).Result)&&isequaln(Rsd,app.SD.Entries(1).Result)&&isequaln(Rsp,app.SPP.Entries(1).Result));

% Snapshots must restore both levels, including a nonvisible FT + SD selection.
app.selectPage('StressTab');app.selectPage('SPPTab');
app.saveView(fullfile(outputFolder,'ft_snapshot.png'),'FTTab');
assert(isequal(app.Tabs.SelectedTab,c.SPPTab)&&isequal(c.FTSDTabs.SelectedTab,c.StressTab));
app.selectPage('StressTab');app.saveView(fullfile(outputFolder,'lissajous_snapshot.png'),'LissajousTab');
assert(isequal(app.Tabs.SelectedTab,c.FTSDTab)&&isequal(c.FTSDTabs.SelectedTab,c.StressTab));

% Stale SD cannot remain visible or be exported as a current component curve.
app.SD.applySettings(struct('last_n_cycles',5));app.selectPage('LissajousTab');
assert(strcmp(app.SD.Entries(1).Status,'stale')&&ismember(app.FT.Entries(1).Status,{'ok','warning'}));
assert(isempty(view.Lines.Elastic.YData)&&isempty(view.Lines.Viscous.YData));
near(view.Lines.Total.XData(:),g/max(abs(g)));
near(view.Lines.Total.YData(:),stress/max(abs(stress)));
groups(false,true,false);
reject(@()app.exportSelected(fullfile(outputFolder,'stale_components')), ...
    fullfile(outputFolder,'stale_components'),'MergedLAOS:LissajousSD');
groups(false,false,false);
reject(@()app.exportSelected(fullfile(outputFolder,'empty_selection')), ...
    fullfile(outputFolder,'empty_selection'),'MergedLAOS:ExportSelection');
assert(~app.Busy&&isfile(input));
report=struct('Passed',true,'ExportRoutes',5,'SnapshotRestoration',true,'PendingAndStaleComponentsRejected',true);
fprintf('SMS-LAOS grouped workflow: navigation, five export routes, previews and snapshot restoration passed.\n');

    function groups(ftsd,lissajous,spp)
        c.ExportFTSD.Value=ftsd;c.ExportLissajous.Value=lissajous;c.ExportSPP.Value=spp;
        c.ExportFTSD.ValueChangedFcn(c.ExportFTSD,[]);
        c.StrainMatchMode.Value='target';c.TargetStrain.Value=20;c.StrainTolerance.Value=.01;
    end
end

function counts(manifest,expected)
assert(isequal([manifest.exportedFTCount manifest.exportedStressCount manifest.exportedSPPCount],expected));
assert(isequal([manifest.methodsRequested.FT manifest.methodsRequested.Stress manifest.methodsRequested.SPP],logical(expected)));
end
function near(actual,expected)
assert(isequal(size(actual),size(expected)),'Displayed curve shape differs.');
assert(max(abs(actual-expected))<1e-12*max(1,max(abs(expected))),'Displayed curve values differ.');
end
function reject(action,folder,id)
caught=false;
try,action();catch ME,caught=true;assert(strcmp(ME.identifier,id),'Expected %s, received %s: %s',id,ME.identifier,ME.message);end
assert(caught&&~isfolder(folder),'Rejected export published a destination.');
end
function found=exactResult(folder,expected)
found=false;files=dir(fullfile(folder,'**','*.mat'));
for k=1:numel(files)
    data=load(fullfile(files(k).folder,files(k).name));
    for name=fieldnames(data)',if isequaln(data.(name{1}),expected),found=true;return;end,end
end
end
function tf=under(h,parent)
tf=false;
while ~isempty(h)&&isgraphics(h)
    if isequal(h,parent),tf=true;return;end
    h=h.Parent;
end
end
