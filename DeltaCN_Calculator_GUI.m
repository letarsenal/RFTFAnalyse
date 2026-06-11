function DeltaCN_Calculator_GUI()
% DeltaCN_Calculator_GUI - 等效载噪比衰减计算器
%
% 功能：计算发射信号对接收信号的等效载噪比衰减 (ΔC/N0)
%   SSC(交叉) = 10*log10(∫ S_rx(f)H_rx(f) · S_tx(f-ΔF)H_tx(f-ΔF)H_rx(f) df)
%   SSC(自身) = 10*log10(∫ [S_rx(f)H_rx(f)]² df)
%   I_alt = P_tx + SSC_cross - Isolation    (dB域)
%   I_ref = P_rx + SSC_self                 (dB域)
%   ΔC/N0 = 10*log10(1 + I_alt / (N0 + I_ref))    N0 = -201.5 dBW/Hz
%
% 支持调制: BOC(m,n) | BPSK(n) | QPSK(n) | AltBOC(m,n) | MBOC(6,1,1/N)

    %% ===== 主窗口 =====
    figW = 1100;
    figH = 820;
    fig = figure('Name', '等效载噪比衰减计算器 (Delta C/N0)', ...
                 'NumberTitle', 'off', ...
                 'Position', [30, 10, figW, figH], ...
                 'Resize', 'on', ...
                 'MenuBar', 'none', ...
                 'ToolBar', 'figure', ...
                 'Color', [0.94 0.94 0.94], ...
                 'SizeChangedFcn', @on_figure_resize);

    data = struct();
    LEFT_X  = 20;        % 左列起始x
    LEFT_W  = 535;       % 左列宽度
    RIGHT_X = 575;       % 右列起始x
    RIGHT_W = 500;       % 绘图区宽度

    % 配色常量
    C_TX    = [0.70 0.15 0.15];   % 发射/干扰 - 红色系
    C_RX    = [0.15 0.25 0.55];   % 接收/目标 - 蓝色系
    C_ISO   = [0.25 0.45 0.25];   % 隔离度 - 绿色系
    C_BG    = [0.94 0.94 0.94];   % 背景灰
    C_RESULT_BG = [1.0 1.0 0.88]; % 结果区底色 - 淡黄

    yTop = figH - 32;

    % ---- 顶栏: f0 + 积分范围 (紧凑一行) ----
    uicontrol('Style','text','String','f0 (MHz):','FontSize',10,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X yTop-2 70 20]);
    data.h_f0 = uicontrol('Style','edit','String','1.023','FontSize',10,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+73 yTop+1 55 24],'Callback',@on_param_changed);

    uicontrol('Style','text','String','积分范围 ±(MHz):','FontSize',10,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+145 yTop-2 115 20]);
    data.h_int_range = uicontrol('Style','edit','String','10.0','FontSize',10,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+263 yTop+1 55 24],'Callback',@on_param_changed);

    % ---- 分隔线工具 ----
    function h = block_sep(y, color)
        if nargin<2, color=[0.7 0.7 0.7]; end
        h = uicontrol('Style','text','String',repmat('─',1,160),'FontSize',6,...
            'ForegroundColor',color,'BackgroundColor',C_BG,...
            'Position',[LEFT_X-5 y LEFT_W+10 8]);
    end

    function h = block_title(y, text, color)
        h = uicontrol('Style','text','String',text,...
            'FontSize',12,'FontWeight','bold','ForegroundColor',color,...
            'BackgroundColor',C_BG,'HorizontalAlignment','left',...
            'Position',[LEFT_X y LEFT_W-10 24]);
    end

    % ============================================================
    %  第1块: 发射信号 (干扰信号)
    % ============================================================
    y = yTop - 38;
    block_title(y, '▌发射信号（干扰信号）', C_TX);

    y = y - 32;
    uicontrol('Style','text','String','中心频率 (MHz):','FontSize',11,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+10 y 110 22]);
    data.h_tx_freq = uicontrol('Style','edit','String','1606.11','FontSize',11,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+125 y+1 80 24],'Callback',@on_param_changed);

    uicontrol('Style','text','String','调制方式:','FontSize',11,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+220 y 70 22]);
    data.h_tx_mod = uicontrol('Style','popupmenu',...
        'String',{'BOC(m,n)','BPSK(n)','QPSK(n)','AltBOC(m,n)','MBOC(6,1,1/11)'},...
        'Value',1,'FontSize',11,'BackgroundColor','white',...
        'Position',[LEFT_X+295 y+2 130 24],...
        'Callback',@(src,~) on_mod_changed(src, 'tx'));

    y = y - 32;
    data.h_tx_m_label = uicontrol('Style','text','String','m:','FontSize',11,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+10 y 22 22]);
    data.h_tx_m = uicontrol('Style','edit','String','1','FontSize',11,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+35 y+1 45 24],'Callback',@on_param_changed);

    data.h_tx_n_label = uicontrol('Style','text','String','n:','FontSize',11,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+95 y 22 22]);
    data.h_tx_n = uicontrol('Style','edit','String','1','FontSize',11,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+120 y+1 45 24],'Callback',@on_param_changed);

    uicontrol('Style','text','String','发射功率 (dBW):','FontSize',11,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+185 y 115 22]);
    data.h_tx_power = uicontrol('Style','edit','String','10','FontSize',11,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+305 y+1 55 24],'Callback',@on_param_changed);

    data.h_tx_desc = uicontrol('Style','text',...
        'String','BOC(1,1)  fs=1.023MHz  fc=1.023MHz',...
        'FontSize',9,'ForegroundColor',[0.45 0.45 0.45],...
        'BackgroundColor',C_BG,'HorizontalAlignment','left',...
        'Position',[LEFT_X+10 y-20 400 16]);

    y = y - 26;  block_sep(y);

    % ============================================================
    %  第2块: 发射滤波器
    % ============================================================
    y = y - 26;
    block_title(y, '发射滤波器（中心频率±）', C_TX);

    y = y - 30;
    data.h_tx_filt_f1 = uicontrol('Style','edit','String','15.0','FontSize',10,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+10 y+1 50 24],'Callback',@on_param_changed);
    uicontrol('Style','text','String','MHz 抑制','FontSize',9,...
        'BackgroundColor',C_BG,'HorizontalAlignment','center',...
        'Position',[LEFT_X+63 y-1 50 18]);
    data.h_tx_filt_attn1 = uicontrol('Style','edit','String','30','FontSize',10,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+115 y+1 38 24],'Callback',@on_param_changed);
    uicontrol('Style','text','String','dB  ──→','FontSize',9,...
        'BackgroundColor',C_BG,'HorizontalAlignment','center',...
        'Position',[LEFT_X+156 y-1 38 18]);

    data.h_tx_filt_f2 = uicontrol('Style','edit','String','30.0','FontSize',10,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+196 y+1 50 24],'Callback',@on_param_changed);
    uicontrol('Style','text','String','MHz 抑制','FontSize',9,...
        'BackgroundColor',C_BG,'HorizontalAlignment','center',...
        'Position',[LEFT_X+249 y-1 50 18]);
    data.h_tx_filt_attn2 = uicontrol('Style','edit','String','60','FontSize',10,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+301 y+1 38 24],'Callback',@on_param_changed);
    uicontrol('Style','text','String','dB','FontSize',9,...
        'BackgroundColor',C_BG,'HorizontalAlignment','center',...
        'Position',[LEFT_X+342 y-1 20 18]);

    y = y - 12;  block_sep(y);

    % ============================================================
    %  第3块: 收发隔离度
    % ============================================================
    y = y - 26;
    block_title(y, '收发隔离度（空间隔离 + 天线隔离）', C_ISO);

    y = y - 30;
    uicontrol('Style','text','String','隔离度:','FontSize',11,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+10 y 65 22]);
    data.h_isolation = uicontrol('Style','edit','String','100','FontSize',11,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+80 y+1 55 24],'Callback',@on_param_changed);
    uicontrol('Style','text','String','dB  (空间传播损耗 + 天线极化/方向性隔离)',...
        'FontSize',9,'ForegroundColor',[0.4 0.4 0.4],...
        'BackgroundColor',C_BG,'HorizontalAlignment','left',...
        'Position',[LEFT_X+145 y+2 380 18]);

    y = y - 15;  block_sep(y);

    % ============================================================
    %  第4块: 接收信号 (目标信号)
    % ============================================================
    y = y - 26;
    block_title(y, '▌接收信号（目标信号）', C_RX);

    y = y - 32;
    uicontrol('Style','text','String','中心频率 (MHz):','FontSize',11,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+10 y 110 22]);
    data.h_rx_freq = uicontrol('Style','edit','String','1575.42','FontSize',11,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+125 y+1 80 24],'Callback',@on_param_changed);

    uicontrol('Style','text','String','调制方式:','FontSize',11,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+220 y 70 22]);
    data.h_rx_mod = uicontrol('Style','popupmenu',...
        'String',{'BOC(m,n)','BPSK(n)','QPSK(n)','AltBOC(m,n)','MBOC(6,1,1/11)'},...
        'Value',1,'FontSize',11,'BackgroundColor','white',...
        'Position',[LEFT_X+295 y+2 130 24],...
        'Callback',@(src,~) on_mod_changed(src, 'rx'));

    y = y - 32;
    data.h_rx_m_label = uicontrol('Style','text','String','m:','FontSize',11,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+10 y 22 22]);
    data.h_rx_m = uicontrol('Style','edit','String','10','FontSize',11,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+35 y+1 45 24],'Callback',@on_param_changed);

    data.h_rx_n_label = uicontrol('Style','text','String','n:','FontSize',11,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+95 y 22 22]);
    data.h_rx_n = uicontrol('Style','edit','String','5','FontSize',11,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+120 y+1 45 24],'Callback',@on_param_changed);

    uicontrol('Style','text','String','接收功率 (dBW):','FontSize',11,...
        'BackgroundColor',C_BG,'HorizontalAlignment','right',...
        'Position',[LEFT_X+185 y 115 22]);
    data.h_rx_power = uicontrol('Style','edit','String','-160','FontSize',11,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+305 y+1 55 24],'Callback',@on_param_changed);

    data.h_rx_desc = uicontrol('Style','text',...
        'String','BOC(10,5)  fs=10.23MHz  fc=5.115MHz',...
        'FontSize',9,'ForegroundColor',[0.45 0.45 0.45],...
        'BackgroundColor',C_BG,'HorizontalAlignment','left',...
        'Position',[LEFT_X+10 y-20 400 16]);

    y = y - 26;  block_sep(y);

    % ============================================================
    %  第5块: 接收滤波器
    % ============================================================
    y = y - 26;
    block_title(y, '接收滤波器（中心频率±）', C_RX);

    y = y - 30;
    data.h_rx_filt_f1 = uicontrol('Style','edit','String','15.0','FontSize',10,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+10 y+1 50 24],'Callback',@on_param_changed);
    uicontrol('Style','text','String','MHz 抑制','FontSize',9,...
        'BackgroundColor',C_BG,'HorizontalAlignment','center',...
        'Position',[LEFT_X+63 y-1 50 18]);
    data.h_rx_filt_attn1 = uicontrol('Style','edit','String','30','FontSize',10,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+115 y+1 38 24],'Callback',@on_param_changed);
    uicontrol('Style','text','String','dB  ──→','FontSize',9,...
        'BackgroundColor',C_BG,'HorizontalAlignment','center',...
        'Position',[LEFT_X+156 y-1 38 18]);

    data.h_rx_filt_f2 = uicontrol('Style','edit','String','30.0','FontSize',10,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+196 y+1 50 24],'Callback',@on_param_changed);
    uicontrol('Style','text','String','MHz 抑制','FontSize',9,...
        'BackgroundColor',C_BG,'HorizontalAlignment','center',...
        'Position',[LEFT_X+249 y-1 50 18]);
    data.h_rx_filt_attn2 = uicontrol('Style','edit','String','60','FontSize',10,...
        'BackgroundColor','white','HorizontalAlignment','center',...
        'Position',[LEFT_X+301 y+1 38 24],'Callback',@on_param_changed);
    uicontrol('Style','text','String','dB','FontSize',9,...
        'BackgroundColor',C_BG,'HorizontalAlignment','center',...
        'Position',[LEFT_X+342 y-1 20 18]);

    y = y - 12;  block_sep(y);

    % ============================================================
    %  计算按钮
    % ============================================================
    y = y - 40;
    data.h_calc_btn = uicontrol('Style','pushbutton',...
        'String','计  算  ΔC/N₀',...
        'FontSize',16,'FontWeight','bold',...
        'ForegroundColor','white',...
        'BackgroundColor',[0.20 0.50 0.80],...
        'Position',[LEFT_X+30 y-5 200 42],...
        'Callback',@on_calculate,...
        'TooltipString','计算等效载噪比衰减');

    % ============================================================
    %  结果显示区 (淡黄底色，更醒目)
    % ============================================================
    y = y - 48;
    % 结果底色框
    uicontrol('Style','text','String','','BackgroundColor',C_RESULT_BG,...
        'Position',[LEFT_X+5 y-85 LEFT_W-10 115]);

    % SSC 信息行
    yR = y;
    data.h_info_ssc = uicontrol('Style','text',...
        'String','SSC(交叉) = -- dB    |    SSC(自身) = -- dB',...
        'FontSize',11,'FontWeight','bold','ForegroundColor',[0.1 0.1 0.1],...
        'BackgroundColor',C_RESULT_BG,'HorizontalAlignment','left',...
        'Position',[LEFT_X+15 yR 500 20]);

    % 功率信息行
    yR = yR - 22;
    data.h_info_power = uicontrol('Style','text',...
        'String','Ialt = -- dBW/Hz    |    Iref = -- dBW/Hz    |    N0 = -201.5 dBW/Hz',...
        'FontSize',10,'ForegroundColor',[0.25 0.25 0.25],...
        'BackgroundColor',C_RESULT_BG,'HorizontalAlignment','left',...
        'Position',[LEFT_X+15 yR 500 18]);

    % 公式行
    yR = yR - 22;
    uicontrol('Style','text','String','ΔC/N₀ = 10·log₁₀( 1 + Ialt / (N₀ + Iref) )',...
        'FontSize',10,'ForegroundColor',[0.3 0.3 0.3],...
        'BackgroundColor',C_RESULT_BG,'HorizontalAlignment','left',...
        'Position',[LEFT_X+15 yR 380 18]);

    % 结果大字
    yR = yR - 28;
    uicontrol('Style','text','String','=','FontSize',18,'FontWeight','bold',...
        'BackgroundColor',C_RESULT_BG,'HorizontalAlignment','left',...
        'Position',[LEFT_X+15 yR 20 30]);
    data.h_result_value = uicontrol('Style','text',...
        'String','-- dB','FontSize',26,'FontWeight','bold',...
        'ForegroundColor',[0.85 0.10 0.10],...
        'BackgroundColor',C_RESULT_BG,'HorizontalAlignment','left',...
        'Position',[LEFT_X+35 yR-3 260 36]);

    % 状态栏
    data.h_status = uicontrol('Style','text',...
        'String','就绪 — 请点击"计算 ΔC/N₀"按钮',...
        'FontSize',9,'ForegroundColor',[0.45 0.45 0.45],...
        'BackgroundColor',C_BG,'HorizontalAlignment','left',...
        'Position',[LEFT_X 2 LEFT_W 18]);

    % ============================================================
    %  右侧: 频谱图 (缩小)
    % ============================================================
    data.h_axes = axes('Parent', fig, ...
        'Units', 'pixels', ...
        'Position', [RIGHT_X, 50, RIGHT_W, 360], ...
        'FontSize', 10);
    title(data.h_axes, '功率谱密度 (PSD) 对比', 'FontSize', 12, 'FontWeight', 'bold');
    xlabel(data.h_axes, '频率偏移 (MHz)', 'FontSize', 10, 'FontWeight', 'bold');
    ylabel(data.h_axes, 'PSD (dB)', 'FontSize', 10, 'FontWeight', 'bold');
    grid(data.h_axes, 'on');
    hold(data.h_axes, 'on');
    h1 = plot(data.h_axes, NaN, NaN, 'b-', 'LineWidth', 2);
    h2 = plot(data.h_axes, NaN, NaN, 'r-', 'LineWidth', 2);
    legend(data.h_axes, [h1, h2], {'接收信号', '发射(干扰)信号'}, ...
        'Location', 'best', 'FontSize', 9);
    hold(data.h_axes, 'off');

    %% ===== 初始化 =====
    on_mod_changed(data.h_rx_mod, 'rx');
    on_mod_changed(data.h_tx_mod, 'tx');

    %% ===== 窗口自适应调整 =====
    function on_figure_resize(~, ~)
        figPos = get(fig, 'Position');
        newW = figPos(3);
        newH = figPos(4);
        if newW < figW, newW = figW; end
        if newH < figH, newH = figH; end
        newAxW = max(280, newW - RIGHT_X - 25);
        newAxH = max(180, newH - 460);
        set(data.h_axes, 'Position', [RIGHT_X, 50, newAxW, newAxH]);
        set(data.h_status, 'Position', [LEFT_X, 2, newW - LEFT_X - 20, 18]);
    end

    %% ==================== 回调函数 ====================
    function on_mod_changed(src, signal_type)
        val = get(src, 'Value');
        if strcmp(signal_type, 'rx')
            h_ml=data.h_rx_m_label; h_m=data.h_rx_m; h_nl=data.h_rx_n_label;
        else
            h_ml=data.h_tx_m_label; h_m=data.h_tx_m; h_nl=data.h_tx_n_label;
        end
        if val==1 || val==4
            set(h_ml,'Visible','on'); set(h_m,'Visible','on');
            set(h_ml,'String','m:'); set(h_nl,'String','n:');
        elseif val==2 || val==3
            set(h_ml,'Visible','off'); set(h_m,'Visible','off');
            set(h_nl,'String','n:');
        else
            set(h_ml,'String','BOC m₂:','Visible','on');
            set(h_m,'Visible','on');
            set(h_nl,'String','1/N:');
        end
        update_desc(signal_type);
    end

    function on_param_changed(~,~)
        update_desc('rx'); update_desc('tx');
    end

    function update_desc(signal_type)
        f0v = str2double(get(data.h_f0,'String'));
        if isnan(f0v)||f0v<=0, f0v=1.023; end
        if strcmp(signal_type,'rx')
            mv=get(data.h_rx_mod,'Value'); nv=str2double(get(data.h_rx_n,'String'));
            mv2=str2double(get(data.h_rx_m,'String')); hd=data.h_rx_desc;
        else
            mv=get(data.h_tx_mod,'Value'); nv=str2double(get(data.h_tx_n,'String'));
            mv2=str2double(get(data.h_tx_m,'String')); hd=data.h_tx_desc;
        end
        if mv==1
            if isnan(mv2)||mv2<=0, mv2=1; end
            if isnan(nv)||nv<=0, nv=1; end
            set(hd,'String',sprintf('BOC(%g,%g)  fs=%.4fMHz  fc=%.4fMHz',mv2,nv,mv2*f0v,nv*f0v));
        elseif mv==2
            if isnan(nv)||nv<=0, nv=1; end
            set(hd,'String',sprintf('BPSK(%g)  fc=%.4fMHz',nv,nv*f0v));
        elseif mv==3
            if isnan(nv)||nv<=0, nv=1; end
            set(hd,'String',sprintf('QPSK(%g)  fc=%.4fMHz',nv,nv*f0v));
        elseif mv==4
            if isnan(mv2)||mv2<=0, mv2=15; end
            if isnan(nv)||nv<=0, nv=10; end
            set(hd,'String',sprintf('AltBOC(%g,%g)  fc=%.4fMHz  r=2m/n=%.2f',mv2,nv,nv*f0v,2*mv2/nv));
        else
            if isnan(mv2)||mv2<=0, mv2=6; end
            if isnan(nv)||nv<=0, nv=11; end
            set(hd,'String',sprintf('MBOC(6,1,1/%g)  BOC(1,1):%g/11 + BOC(%g,1):1/%g',nv,nv-1,mv2,nv));
        end
    end

    %% ===== 滤波器响应计算 =====
    function attn_lin = filt_response(f_offset, f1, attn1_dB, f2, attn2_dB)
        f_abs = abs(f_offset);
        if f_abs <= f1
            attn_lin = 1.0;
        elseif f_abs >= f2
            attn_lin = 10^(-attn2_dB/10);
        else
            frac = (f_abs - f1) / (f2 - f1);
            attn_dB = attn1_dB + frac * (attn2_dB - attn1_dB);
            attn_lin = 10^(-attn_dB/10);
        end
    end

    %% ==================== 主计算 ====================
    function on_calculate(~, ~)
        set(data.h_status,'String','正在计算...','ForegroundColor',[0.8 0.5 0.0]);
        drawnow;
        try
            f0v  = get_num_pos(data.h_f0, 1.023) * 1e6;
            intR = get_num_pos(data.h_int_range, 10.0) * 1e6;

            % --- 系统链路参数 ---
            txPower_dBW = get_num_any(data.h_tx_power, 10);
            isolation_dB = get_num_pos(data.h_isolation, 100);
            rxPower_dBW = get_num_any(data.h_rx_power, -160);

            % --- 发射信号 (干扰) ---
            fc_tx = get_num_pos(data.h_tx_freq, 1606.11) * 1e6;
            if fc_tx<=0, error('发射信号中心频率无效！'); end
            tMod=get(data.h_tx_mod,'Value');
            tN=get_num_pos(data.h_tx_n,5); tM=0;
            if tMod==1, tM=get_num_pos(data.h_tx_m,10); end
            if tMod==4, tM=get_num_pos(data.h_tx_m,15); end
            if tMod==5, tM=get_num_pos(data.h_tx_m,6); end
            txF1 = get_num_pos(data.h_tx_filt_f1, 15.0)*1e6;
            txAttn1 = get_num_allow_zero(data.h_tx_filt_attn1, 30);
            txF2 = get_num_pos(data.h_tx_filt_f2, 30.0)*1e6;
            txAttn2 = get_num_allow_zero(data.h_tx_filt_attn2, 60);

            % --- 接收信号 (目标) ---
            fc_rx = get_num_pos(data.h_rx_freq, 1575.42) * 1e6;
            if fc_rx<=0, error('接收信号中心频率无效！'); end
            rMod=get(data.h_rx_mod,'Value');
            rN=get_num_pos(data.h_rx_n,1); rM=0;
            if rMod==1, rM=get_num_pos(data.h_rx_m,1); end
            if rMod==4, rM=get_num_pos(data.h_rx_m,15); end
            if rMod==5, rM=get_num_pos(data.h_rx_m,6); end
            rxF1 = get_num_pos(data.h_rx_filt_f1, 15.0)*1e6;
            rxAttn1 = get_num_allow_zero(data.h_rx_filt_attn1, 30);
            rxF2 = get_num_pos(data.h_rx_filt_f2, 30.0)*1e6;
            rxAttn2 = get_num_allow_zero(data.h_rx_filt_attn2, 60);

            % --- 频率向量 ---
            dF_signed = fc_tx - fc_rx;
            dF_abs = abs(dF_signed);
            plot_range = max(3*dF_abs, 3*intR);
            freq_step = 1000;
            freq = (-plot_range : freq_step : plot_range);

            % --- 接收信号 PSD (含接收滤波器) ---
            rxPSD = zeros(size(freq));
            for k=1:length(freq)
                raw = psd_val(freq(k), rMod, rM, rN, f0v);
                raw = raw * filt_response(freq(k), rxF1, rxAttn1, rxF2, rxAttn2);
                rxPSD(k) = raw;
            end

            % --- 发射信号 PSD (发射滤波器 + 接收滤波器) ---
            txPSD_filt = zeros(size(freq));
            for k=1:length(freq)
                f_tx = freq(k) - dF_signed;
                f_rx = freq(k);
                raw = psd_val(f_tx, tMod, tM, tN, f0v);
                raw = raw * filt_response(f_tx, txF1, txAttn1, txF2, txAttn2);
                raw = raw * filt_response(f_rx, rxF1, rxAttn1, rxF2, rxAttn2);
                txPSD_filt(k) = raw;
            end

            % ==== SSC(交叉) ====
            SSC_cross_val=0; cnt_c=0;
            for k=1:length(freq)
                if abs(freq(k)) <= intR
                    a=rxPSD(k); b=txPSD_filt(k);
                    if ~isnan(a)&&~isnan(b)&&~isinf(a)&&~isinf(b)
                        SSC_cross_val=SSC_cross_val+a*b*freq_step; cnt_c=cnt_c+1;
                    end
                end
            end
            SSC_cross_dB = -Inf;
            if SSC_cross_val>0, SSC_cross_dB=10*log10(SSC_cross_val); end

            % ==== SSC(自身) ====
            SSC_self_val=0; cnt_s=0;
            for k=1:length(freq)
                if abs(freq(k)) <= intR
                    v=rxPSD(k);
                    if ~isnan(v)&&~isinf(v)
                        SSC_self_val=SSC_self_val+v*v*freq_step; cnt_s=cnt_s+1;
                    end
                end
            end
            SSC_self_dB = -Inf;
            if SSC_self_val>0, SSC_self_dB=10*log10(SSC_self_val); end

            % ==== ΔC/N0 ====
            I_alt_dB = txPower_dBW + SSC_cross_dB - isolation_dB;
            I_alt_lin = 10^(I_alt_dB/10);
            I_ref_dB = rxPower_dBW + SSC_self_dB;
            I_ref_lin = 10^(I_ref_dB/10);
            N0_dB = -201.5;
            N0_lin = 10^(N0_dB/10);
            delta_ratio = 1 + I_alt_lin / (N0_lin + I_ref_lin);
            delta_CN0_dB = 10*log10(delta_ratio);

            % ==== 更新显示 ====
            crossStr = iff(isfinite(SSC_cross_dB), sprintf('%.2f dB',SSC_cross_dB), '-Inf dB');
            selfStr = iff(isfinite(SSC_self_dB), sprintf('%.2f dB',SSC_self_dB), '-Inf dB');
            altStr  = iff(isfinite(I_alt_dB), sprintf('%.2f',I_alt_dB), '-Inf');
            refStr  = iff(isfinite(I_ref_dB), sprintf('%.2f',I_ref_dB), '-Inf');

            set(data.h_info_ssc,'String',...
                sprintf('SSC(交叉) = %s    |    SSC(自身) = %s', crossStr, selfStr));
            set(data.h_info_power,'String',...
                sprintf('Ialt = %s dBW/Hz    |    Iref = %s dBW/Hz    |    N0 = -201.5 dBW/Hz', altStr, refStr));

            if isfinite(delta_CN0_dB)
                set(data.h_result_value,'String',sprintf('%.3f dB',delta_CN0_dB),...
                    'ForegroundColor',[0.85 0.10 0.10]);
            else
                set(data.h_result_value,'String','-- dB','ForegroundColor',[0.85 0.10 0.10]);
            end

            % ==== 绘图 ====
            cla(data.h_axes);
            plot(data.h_axes, freq/1e6, 10*log10(rxPSD+eps), 'b-','LineWidth',2);
            hold(data.h_axes,'on');
            plot(data.h_axes, freq/1e6, 10*log10(txPSD_filt+eps), 'r-','LineWidth',2);
            yl=ylim(data.h_axes);
            plot(data.h_axes,[0 0],yl,'--','LineWidth',1.2,'Color',[0.3 0.4 0.9]);
            plot(data.h_axes,[dF_signed dF_signed]/1e6,yl,'--','LineWidth',1.2,'Color',[0.9 0.3 0.3]);
            plot(data.h_axes,[-intR -intR]/1e6,yl,':','LineWidth',0.8,'Color',[0.55 0.55 0.55]);
            plot(data.h_axes,[intR intR]/1e6,yl,':','LineWidth',0.8,'Color',[0.55 0.55 0.55]);
            if rxAttn2>0||rxAttn1>0
                plot(data.h_axes,[-rxF1 -rxF1]/1e6,yl,'-.','LineWidth',0.7,'Color',[0.3 0.5 0.3]);
                plot(data.h_axes,[rxF1 rxF1]/1e6,yl,'-.','LineWidth',0.7,'Color',[0.3 0.5 0.3]);
                plot(data.h_axes,[-rxF2 -rxF2]/1e6,yl,'--','LineWidth',0.7,'Color',[0.3 0.5 0.3]);
                plot(data.h_axes,[rxF2 rxF2]/1e6,yl,'--','LineWidth',0.7,'Color',[0.3 0.5 0.3]);
            end
            if txAttn2>0||txAttn1>0
                plot(data.h_axes,[-txF1 -txF1]/1e6,yl,'-.','LineWidth',0.7,'Color',[0.7 0.4 0.4]);
                plot(data.h_axes,[txF1 txF1]/1e6,yl,'-.','LineWidth',0.7,'Color',[0.7 0.4 0.4]);
                plot(data.h_axes,[-txF2 -txF2]/1e6,yl,'--','LineWidth',0.7,'Color',[0.7 0.4 0.4]);
                plot(data.h_axes,[txF2 txF2]/1e6,yl,'--','LineWidth',0.7,'Color',[0.7 0.4 0.4]);
            end
            hold(data.h_axes,'off');
            grid(data.h_axes,'on');
            xlim(data.h_axes,[-max(dF_abs*1.5,intR*4)/1e6, max(dF_abs*1.5,intR*4)/1e6]);

            rLab=sig_label('RX',rMod,rM,rN,fc_rx);
            tLab=sig_label('TX',tMod,tM,tN,fc_tx);
            legEntries={rLab,tLab,[rLab ' 中心'],[tLab ' 中心'],'积分边界'};
            if rxAttn2>0||rxAttn1>0, legEntries{end+1}='收滤波 f1/f2'; end
            if txAttn2>0||txAttn1>0, legEntries{end+1}='发滤波 f1/f2'; end
            legend(data.h_axes,legEntries,'Location','best','FontSize',8);
            title(data.h_axes,sprintf('PSD  (ΔC/N_0=%.2f dB  |  SSC=%.1f dB)',delta_CN0_dB,SSC_cross_dB),...
                'FontSize',12,'FontWeight','bold');

            set(data.h_status,'String',...
                sprintf('完成！ ΔC/N₀=%.3f dB | SSC(交叉)=%.2f  SSC(自身)=%.2f | Ialt=%s  Iref=%s dBW/Hz | 点数:%d+%d',...
                delta_CN0_dB,SSC_cross_dB,SSC_self_dB,altStr,refStr,cnt_c,cnt_s),...
                'ForegroundColor',[0.2 0.6 0.2]);

            fprintf('\n========== ΔC/N0 等效载噪比衰减 ==========\n');
            fprintf('RX: %s @ %.2f MHz | Prx=%.1f dBW\n',rLab,fc_rx/1e6,rxPower_dBW);
            fprintf('TX: %s @ %.2f MHz | Ptx=%.1f dBW\n',tLab,fc_tx/1e6,txPower_dBW);
            fprintf('ΔF=%.2f MHz | Isolation=%.0f dB\n',dF_abs/1e6,isolation_dB);
            fprintf('SSC(交叉)=%.2f dB | SSC(自身)=%.2f dB\n',SSC_cross_dB,SSC_self_dB);
            fprintf('Ialt=%.2f dBW/Hz | Iref=%.2f dBW/Hz | N0=%.1f dBW/Hz\n',I_alt_dB,I_ref_dB,N0_dB);
            fprintf('ΔC/N0 = 10*log10(1 + %.4e/(%.4e+%.4e)) = %.3f dB\n',I_alt_lin,N0_lin,I_ref_lin,delta_CN0_dB);
            fprintf('=============================================\n\n');
        catch err
            set(data.h_status,'String',['错误: ' err.message],'ForegroundColor',[0.9 0.2 0.2]);
            errordlg(['计算出错: ' err.message],'错误','modal');
        end
    end

    %% ==================== 工具函数 ====================
    function v = get_num_pos(h, default_val)
        v = str2double(get(h,'String'));
        if isnan(v)||v<=0, v=default_val; set(h,'String',num2str(default_val)); end
    end
    function v = get_num_allow_zero(h, default_val)
        v = str2double(get(h,'String'));
        if isnan(v)||v<0, v=default_val; set(h,'String',num2str(default_val)); end
    end
    function v = get_num_any(h, default_val)
        v = str2double(get(h,'String'));
        if isnan(v), v=default_val; set(h,'String',num2str(default_val)); end
    end
    function r = iff(cond, tval, fval)
        if cond, r=tval; else r=fval; end
    end

    function p = psd_val(f, mod_type, m, n, f0v)
        if mod_type==1
            fs=m*f0v; fc=n*f0v;
            if abs(f)<1e-12, p=0;
            else, num=tan(pi*f/(2*fs))*sin(pi*f/fc); p=fc*(num/(pi*f))^2; end
        elseif mod_type==4
            fc=n*f0v; ratio=2*m/n;
            if abs(f)<1e-12, p=3/(4*ratio^2*fc);
            else
                a=pi*f/(ratio*fc); a2=pi*f/(2*ratio*fc);
                bracket=cos(a)^2-cos(a)-2*cos(a)*cos(a2)+2;
                p=fc/(pi*f)^2*(cos(pi*f/fc)^2/cos(a)^2)*bracket;
            end
        elseif mod_type==5
            N=n; m2=m; p=(N-1)/N*psd_boc(f,1,1,f0v)+1/N*psd_boc(f,m2,1,f0v);
        else
            fc=n*f0v;
            if abs(f)<1e-12, p=1/fc; else p=fc*(sin(pi*f/fc)/(pi*f))^2; end
        end
    end
    function pb=psd_boc(f,m,n,f0v)
        fs=m*f0v; fc=n*f0v;
        if abs(f)<1e-12, pb=0;
        else, num=tan(pi*f/(2*fs))*sin(pi*f/fc); pb=fc*(num/(pi*f))^2; end
    end
    function lab=sig_label(prefix,mod_type,m,n,fc)
        if mod_type==1,      lab=sprintf('%s:BOC(%g,%g)@%.2fMHz',prefix,m,n,fc/1e6);
        elseif mod_type==2,  lab=sprintf('%s:BPSK(%g)@%.2fMHz',prefix,n,fc/1e6);
        elseif mod_type==3,  lab=sprintf('%s:QPSK(%g)@%.2fMHz',prefix,n,fc/1e6);
        elseif mod_type==4,  lab=sprintf('%s:AltBOC(%g,%g)@%.2fMHz',prefix,m,n,fc/1e6);
        else,               lab=sprintf('%s:MBOC(6,1,1/%g)@%.2fMHz',prefix,n,fc/1e6);
        end
    end
end
