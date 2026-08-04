function ALPM_filter_debug2(input_path, img_dir, img_ext, sigma_x, sigma_y)
% ALPM_filter_debug2 调试版本2（可交互选择基准影像）
% 第一幅影像显示最近邻8个点，其余影像显示对应匹配点
% 超出窗口的邻域在旁边文字列出，无对应点的也标注
%
% 调用示例:
%   ALPM_filter_debug2('F:\match.txt', 'F:\images')
%   ALPM_filter_debug2('F:\match.txt', 'F:\images', 'jpg', 0.5, 0.5)

if nargin < 3;  img_ext = 'jpg';  end
if nargin < 4;  sigma_x = 0.5;   end
if nargin < 5;  sigma_y = 0.5;   end

%% ── 读取数据 ──────────────────────────────
data     = importdata(input_path);
imagenum = size(data, 2) / 2;
numpts   = size(data, 1);
fprintf('读取完成: %d 点 × %d 影像\n', numpts, imagenum);

%% ── 读取影像 ──────────────────────────────────
imgs = cell(imagenum, 1);
for j = 1:imagenum
    img_path = fullfile(img_dir, sprintf('DJI_%04d.%s', j, img_ext));
    if exist(img_path, 'file')
        imgs{j} = imread(img_path);
    else
        fprintf('警告：找不到影像 %s\n', img_path);
    end
end

%% ── 建立 KD-Tree ─────────────────────────────
kdtrees = cell(imagenum,1);
valid_rows = cell(imagenum,1);

for j = 1:imagenum
    col_x = data(:,2*j-1);
    col_y = data(:,2*j);
    idx   = find(col_x~=0 & col_y~=0);
    pts   = [col_x(idx), col_y(idx)];
    if length(idx) > 1
        kdtrees{j} = KDTreeSearcher(pts);
        valid_rows{j} = idx;
    end
end

%% ── 参数 ───────────────────────────────────
half_win = 45;
colors   = lines(8);
figs     = [];
i        = 1;

%% ── 主循环 ─────────────────────────────────
while i <= numpts
    row = data(i,:);

    % 有效影像
    valid_j = [];
    for j = 1:imagenum
        if row(2*j-1)~=0 && row(2*j)~=0
            valid_j(end+1) = j;
        end
    end
    n_show = length(valid_j);
    if n_show == 0
        i = i + 1;
        continue;
    end

    %% ── 交互选择基准影像 ─────────────────────
    fprintf('有效影像编号: %s\n', mat2str(valid_j));
    prompt = sprintf('选择基准影像编号（默认 %d）:', valid_j(1));
    user_input = input(prompt,'s');
    if isempty(user_input)
        j1 = valid_j(1); % 默认第一幅有效影像
    else
        j_sel = str2double(user_input);
        if isnan(j_sel) || ~ismember(j_sel, valid_j)
            fprintf('无效选择，使用默认基准影像 %d\n', valid_j(1));
            j1 = valid_j(1);
        else
            j1 = j_sel;
        end
    end
    x1_center = row(2*j1 - 1);
    y1_center = row(2*j1);

    %% ── 基准影像查询最近邻8个点 ─────────────
    nb_x    = nan(8, imagenum);
    nb_y    = nan(8, imagenum);
    nb_dist = nan(8, imagenum);
    nb_rows = nan(8, imagenum);

    if ~isempty(kdtrees{j1})
        [idx_in_tree,dists] = knnsearch(kdtrees{j1}, [x1_center,y1_center],'K',9);
        nb_r = valid_rows{j1}(idx_in_tree);
        dists = dists(:); nb_r = nb_r(:);
        mask = (nb_r~=i) & (dists>0);
        nb_r = nb_r(mask);
        dists = dists(mask);
        k = min(8,length(nb_r));
        if k>0
            nb_rows(1:k,j1) = nb_r(1:k);
            nb_dist(1:k,j1) = dists(1:k);
            nb_x(1:k,j1) = data(nb_r(1:k),2*j1-1);
            nb_y(1:k,j1) = data(nb_r(1:k),2*j1);
        end
    end

    %% ── 其余影像：按基准影像邻居行号找对应点 ─────────────
    for jp = 1:n_show
        j = valid_j(jp);
        if j==j1; continue; end
        for m=1:8
            row_idx = nb_rows(m,j1);
            if isnan(row_idx); continue; end
            xm = data(row_idx,2*j-1);
            ym = data(row_idx,2*j);
            if xm~=0 && ym~=0
                nb_x(m,j) = xm;
                nb_y(m,j) = ym;
                xc = row(2*j-1); yc = row(2*j);
                nb_dist(m,j) = sqrt((xm-xc)^2 + (ym-yc)^2);
            end
        end
    end

    %% ── 关闭上一行 figure ─────────────
    for f=figs
        if ishandle(f); close(f); end
    end
    figs = [];

    %% ── 布局及显示 ─────────────
    ncols_img = ceil(sqrt(n_show));
    nrows_img = ceil(n_show/ncols_img);
    total_cols = ncols_img*2;
    total_rows = nrows_img;
    fig = figure('Name',sprintf('点 %d / %d',i,numpts),'Position',[30 30 1800 900]);
    figs = [figs, fig];

    for p=1:n_show
        j = valid_j(p);
        x = row(2*j-1); y = row(2*j);

        row_p = ceil(p/ncols_img);
        col_p = mod(p-1,ncols_img)+1;
        img_sp_idx = (row_p-1)*total_cols + (col_p-1)*2 +1;
        text_sp_idx = img_sp_idx +1;

        % 图像 subplot
        subplot(total_rows,total_cols,img_sp_idx);
        if ~isempty(imgs{j})
            img_j = imgs{j};
            [h,w,~] = size(img_j);
            x1 = max(1,round(x)-half_win);
            x2 = min(w, round(x)+half_win);
            y1 = max(1,round(y)-half_win);
            y2 = min(h, round(y)+half_win);
            crop = img_j(y1:y2,x1:x2,:);
            imshow(crop); hold on;
            lx = x - x1 +1; ly = y - y1 +1;
            crop_w = size(crop,2); crop_h = size(crop,1);

            % 中心点
            plot(lx,ly,'y+','MarkerSize',16,'LineWidth',2);
            plot(lx,ly,'yo','MarkerSize',10,'LineWidth',2);

            % 8个邻居
            for m=1:8
                nx = nb_x(m,j); ny = nb_y(m,j);
                if isnan(nx); continue; end
                lnx = nx - x1 +1; lny = ny - y1 +1;
                if lnx>=1 && lnx<=crop_w && lny>=1 && lny<=crop_h
                    plot(lnx,lny,'.','Color',colors(m,:),'MarkerSize',14);
                    plot([lx,lnx],[ly,lny],'-','Color',colors(m,:),'LineWidth',1.2);
                    text(lnx+2,lny,num2str(m),'Color',colors(m,:),'FontSize',8);
                end
            end
            hold off;
        else
            axis off; text(0.5,0.5,'无影像','HorizontalAlignment','center');
        end

        if j==j1
            title(sprintf('img%d [基准]',j),'FontSize',8,'Color',[0.8 0.6 0]);
        else
            title(sprintf('img%d',j),'FontSize',8,'Color',[0.3 0.3 0.3]);
        end

        % 文字 subplot
        subplot(total_rows,total_cols,text_sp_idx);
        axis off;
        text_lines = {};
        for m=1:8
            nx = nb_x(m,j); ny = nb_y(m,j); nd = nb_dist(m,j);
            if isnan(nx)
                text_lines{end+1} = sprintf('\\color[rgb]{0.5 0.5 0.5}#%d: 无匹配', m);
            else
                rgb = colors(m,:);
                text_lines{end+1} = sprintf('\\color[rgb]{%.2f %.2f %.2f}#%d: %.1fpx', rgb(1), rgb(2), rgb(3), m, nd);
            end
        end
        y_step = 1/(length(text_lines)+1);
        for ti=1:length(text_lines)
            text(0.05,1-ti*y_step,text_lines{ti},'Units','normalized','FontSize',7.5,'Interpreter','tex','VerticalAlignment','middle');
        end
    end

    sgtitle(sprintf('点 %d / %d   基准: img%d', i, numpts, j1),'FontSize',12,'FontWeight','bold');

    %% ── 命令行交互 下一步/上一点/跳转/退出 ─────────
    fprintf('Enter=下一点  p=上一点  s=跳转  q=退出\n');
    key = input('', 's');
    if strcmp(key,'q'); break; end
    if strcmp(key,'p'); i = max(1,i-1); continue; end
    if strcmp(key,'s')
        idx_jump = input('跳转到第几点? ');
        if isnumeric(idx_jump) && idx_jump>=1 && idx_jump<=numpts
            i = idx_jump; continue;
        end
    end

    i = i +1;
end

% 关闭所有图
for f=figs
    if ishandle(f); close(f); end
end

end