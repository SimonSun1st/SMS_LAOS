classdef SMS_LAOS_app_Lissajous_view < handle
    % Review measured and decomposed loops for the selected file.
    % The host supplies a current SD result or [] when its settings are stale.
    properties (SetAccess=private)
        Container
        Controls=struct()
        Axes=struct()
        Lines=struct()
    end
    properties (Access=private)
        Data=[]
        SourceName=''
        WindowText=''
    end
    methods
        function view=SMS_LAOS_app_Lissajous_view(parent)
            view.Container=uigridlayout(parent,[3 1]);
            view.Container.RowHeight={32,45,'1x'};
            view.Container.Padding=[14 10 14 10];
            head=uigridlayout(view.Container,[1 3]);
            head.ColumnWidth={'1x',78,160};head.Padding=[0 0 0 0];
            view.Controls.Source=uilabel(head,'Text','Lissajous','FontWeight','bold','Interpreter','none');
            uilabel(head,'Text','View axes');
            view.Controls.AxisScale=uidropdown(head,'Items',{'Physical units','Normalised'}, ...
                'ItemsData',{'dimensional','normalised'},'Value','dimensional', ...
                'ValueChangedFcn',@(~,~)view.draw());
            view.Controls.Info=uilabel(view.Container,'Text','','WordWrap','on','FontColor',[.35 .4 .48]);
            plots=uigridlayout(view.Container,[1 3]);plots.Padding=[0 0 0 0];plots.ColumnSpacing=12;
            names={'Total','Elastic','Viscous'};
            titles={'Total stress vs strain','Elastic stress vs strain','Viscous stress vs strain rate'};
            colours=[.12 .35 .69;.78 .34 .12;.18 .55 .40];
            for k=1:3
                ax=uiaxes(plots,'Box','on','FontSize',11,'FontName','Arial');
                ax.TitleFontSizeMultiplier=1.1;ax.LabelFontSizeMultiplier=1;
                title(ax,titles{k});grid(ax,'on');ax.GridAlpha=.12;
                view.Axes.(names{k})=ax;
                view.Lines.(names{k})=line(ax,NaN,NaN,'LineWidth',1.2,'Color',colours(k,:));
            end
            view.render([],[],'');
        end

        function render(view,preview,sdResult,sourceName)
            if nargin<4,sourceName='';end
            view.SourceName=char(sourceName);view.Data=[];view.WindowText='';
            if ~isempty(preview)
                if isempty(view.SourceName),view.SourceName=preview.source.name;end
                view.Data=struct('Strain',preview.strain(:),'Rate',[],'Total',preview.stress(:), ...
                    'Elastic',[],'Viscous',[]);
                view.WindowText='Measured waveform. Run Stress decomposition in FT + SD to view the elastic and viscous components.';
                if view.matchingSD(preview,sdResult)
                    view.Data=struct('Strain',sdResult.strain(:),'Rate',sdResult.gammadot(:), ...
                        'Total',sdResult.stress(:),'Elastic',sdResult.stress_elastic(:), ...
                        'Viscous',sdResult.stress_viscous(:));
                    view.WindowText=sprintf('Entire SD analysis window · %d cycles. All three plots share the same mean-centred samples.',sdResult.n_cycles_used);
                end
            end
            view.draw();
        end

        function setLocked(view,locked)
            view.Controls.AxisScale.Enable=~logical(locked);
        end

        function delete(view)
            if ~isempty(view.Container)&&isvalid(view.Container),delete(view.Container);end
        end
    end
    methods (Access=private)
        function draw(view)
            names={'Total','Elastic','Viscous'};
            normalised=strcmp(view.Controls.AxisScale.Value,'normalised');
            xlabels={'Strain (%)','Strain (%)','Strain rate (s^{-1})'};
            ylabels={'Total stress (Pa)','Elastic stress (Pa)','Viscous stress (Pa)'};
            if normalised
                xlabels={'Strain / peak |strain|','Strain / peak |strain|','Strain rate / peak |strain rate|'};
                ylabels={'Total stress / peak |total stress|','Elastic stress / peak |total stress|', ...
                    'Viscous stress / peak |total stress|'};
            end
            for k=1:3
                set(view.Lines.(names{k}),'XData',[],'YData',[]);
                xlabel(view.Axes.(names{k}),xlabels{k});ylabel(view.Axes.(names{k}),ylabels{k});
            end
            view.Controls.Source.Text=view.SourceName;
            view.Controls.Source.Tooltip=view.SourceName;
            if isempty(view.Data)
                view.Controls.Source.Text='Lissajous';
                view.Controls.Info.Text='Select a loaded file to inspect its Lissajous curves.';
                return
            end
            d=view.Data;
            strain=100*d.Strain;rate=d.Rate;total=d.Total;elastic=d.Elastic;viscous=d.Viscous;
            view.Controls.Info.Text=view.WindowText;
            if normalised
                references=[max(abs(d.Strain)),max(abs(total))];
                if ~isempty(rate),references(end+1)=max(abs(rate));end
                if any(~isfinite(references)|references<=0)
                    view.Controls.Info.Text='Normalised axes need finite, nonzero strain and total-stress peaks, and a nonzero strain-rate peak for viscous stress. Choose physical units to inspect this file.';
                    return
                end
                strain=d.Strain/references(1);total=total/references(2);
                elastic=elastic/references(2);viscous=viscous/references(2);
                if ~isempty(rate),rate=rate/references(3);end
                view.Controls.Info.Text=[view.WindowText ' All stresses use the peak absolute total stress.'];
            end
            set(view.Lines.Total,'XData',strain,'YData',total);
            if ~isempty(elastic)
                set(view.Lines.Elastic,'XData',strain,'YData',elastic);
                set(view.Lines.Viscous,'XData',rate,'YData',viscous);
            end
            for k=1:3,axis(view.Axes.(names{k}),'padded');end
        end

        function valid=matchingSD(~,preview,result)
            required={'strain','stress','gammadot','stress_elastic','stress_viscous','source','n_cycles_used'};
            valid=isstruct(result)&&isscalar(result)&&all(isfield(result,required));
            if ~valid,return;end
            % Compare the shared file signature across method-specific metadata.
            fields={'path','bytes','datenum'};
            valid=all(isfield(result.source,fields))&&all(isfield(preview.source,fields));
            if ~valid,return;end
            valid=strcmp(result.source.path,preview.source.path) && ...
                result.source.bytes==preview.source.bytes && result.source.datenum==preview.source.datenum;
            if ~valid,return;end
            if isfield(result,'input_settings')&&isfield(preview,'options')
                for field=fieldnames(result.input_settings)'
                    valid=isfield(preview.options,field{1})&&isequaln(result.input_settings.(field{1}),preview.options.(field{1}));
                    if ~valid,return;end
                end
            end
            lengths=[numel(result.strain),numel(result.stress),numel(result.gammadot), ...
                numel(result.stress_elastic),numel(result.stress_viscous)];
            valid=all(lengths==lengths(1))&&lengths(1)>0;
        end
    end
end
