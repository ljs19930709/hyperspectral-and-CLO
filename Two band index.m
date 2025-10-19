close all
clc
clear

% 设置随机数生成器的种子，根据需要修改
rng(1121); 

% 输入全部数据
ALL_DATA = xlsread('C:\Users\ABC\Documents\MATLAB\GC97m.xlsx');

% 提取农学数据（假设第一行为农学数据）
ALL_Y = ALL_DATA(1, :);
% 提取光谱数据（假设第二行到最后一行为光谱数据）
ALL_X = ALL_DATA(2:end, :);

% 获取样本数量
sample_num = size(ALL_X, 2);

% 随机打乱样本顺序
shuffled_indices = randperm(sample_num);
shuffled_X = ALL_X(:, shuffled_indices);
shuffled_Y = ALL_Y(:, shuffled_indices);

% 按照3:1的比例划分数据集
train_size = floor(sample_num * 3 / 4);
%train_size = floor(sample_num * 2 / 3);
JM_X = shuffled_X(:, 1:train_size); % 建模集光谱数据
JM_Y = shuffled_Y(:, 1:train_size); % 建模集农学数据
JY_X = shuffled_X(:, train_size + 1:end); % 检验集光谱数据
JY_Y = shuffled_Y(:, train_size + 1:end); % 检验集农学数据

%% 自定义两波段公式
%        tVI=x./y;
%      (x-y)./(x+y)
%     x-y

OK = 1;
%%
% 输入第一波段范围以及间距,按需修改！！
Wxmin = 400;
Wxmax = 1000;
Wdx = 5;
% 输入第二波段范围以及间距
Wymin = 400;
Wymax = 1000;
Wdy = 5;
% 图中所需前百分数
K = 500;
%%
JMY1 = JM_Y; % 提取建模农学数据
JYY1 = JY_Y; % 提取检验农学数据

A = JM_X; % 提取建模光谱数据
B = JY_X; % 提取检验光谱数据
%%
A1 = A(Wxmin - 399:Wxmax - 399, :); % 提取建模第一波段，n-1
A2 = A(Wymin - 399:Wymax - 399, :); % 提取建模第二波段

B1 = B(Wxmin - 399:Wxmax - 399, :); % 提取检验第一波段
B2 = B(Wymin - 399:Wymax - 399, :); % 提取检验第二波段
%% 减量构建建模小矩阵
a1 = size(A1);
a2 = size(A2);

AM1 = (a1(1) - rem(a1(1), Wdx)) / Wdx; % ytc:整除，向下取整。fix(a1/Wdx)或者ceil(a1/Wdx)也可，且运行速率约为3倍

AM2 = (a2(1) - rem(a2(1), Wdy)) / Wdy;

A11 = zeros(AM1, a1(2));
A21 = zeros(AM2, a2(2));

JMM = a1(2);

for x = 1:AM1;
    A11(x, :) = A1(Wdx * (x - 1) + 1, :);
end
for y = 1:AM2;
    A21(y, :) = A2(Wdy * (y - 1) + 1, :);
end

%% 构建建模所需矩阵
JMR2 = zeros(AM1, AM2);
JMX0 = zeros(AM1, AM2);
JMX1 = zeros(AM1, AM2);
JMX2 = zeros(AM1, AM2);
JMSE = zeros(AM1, AM2);
JMPX = zeros(1, JMM);
JMBias = zeros(AM1, AM2); % 新增：建模集偏差矩阵
JMRMSE = zeros(AM1, AM2); % 新增：建模集RMSE矩阵

%% 减量构建检验小矩阵 

b1 = size(B1);
b2 = size(B2);

BM1 = (b1(1) - rem(b1(1), Wdx)) / Wdx;
BM2 = (b2(1) - rem(b2(1), Wdy)) / Wdy;

B11 = zeros(BM1, b1(2));
B21 = zeros(BM2, b2(2));

JYM = b1(2);

for x = 1:BM1;
    B11(x, :) = B1(Wdx * (x - 1) + 1, :);
end
for y = 1:BM2;
    B21(y, :) = B2(Wdy * (y - 1) + 1, :);
end
%% 构建检验所需矩阵

JYR2 = zeros(BM1, BM2);
JYRE = zeros(BM1, BM2);
SLOP = zeros(BM1, BM2);
JYSLOP = zeros(BM1, BM2);
RMSE = zeros(BM1, BM2);
RRMSE = zeros(BM1, BM2);
JYPX = zeros(1, JYM);
CS = zeros(BM1, BM2);
JYBias = zeros(BM1, BM2); % 新增：检验集偏差矩阵
JYRRMSE = zeros(BM1, BM2); % 新增：检验集RMSE矩阵

OK = 2

%% 进行建模两波段任意循环

for x1 = 1:AM1;
    for y1 = 1:AM2;

        x = A11(x1, :);
        y = A21(y1, :);

        tVI =(x-y)./(x+y); % 新构建的植被指数（可以根据需要自行修改）乘除法要加（.）加减法不需要（1）
        %x-y,  x.*y (x-y)./(x+y)
        tVIs = [ones(JMM, 1), tVI']; % 线性  
        % tVIs=[ones(JMM,1),tVI',tVI'.^2];                             % 二项式
        [b, bint, r, rint, stats] = regress(JMY1', tVIs);
        JMR2(x1, y1) = stats(1);
        JMX0(x1, y1) = b(1); % 模型常数项
        JMX1(x1, y1) = b(2); % 模型第一项
        % JMX2(x1,y1)=b(3);                                            % 模型最高项系数
        JMSE(x1, y1) = sqrt(r(1).^2); % 模型残差
        % 计算建模集的偏差
        YC = tVI.* JMX1(x1, y1) + JMX0(x1, y1); % 线性
        JMBias(x1, y1) = mean(YC - JMY1);
        % 计算建模集的RMSE
        JMRMSE(x1, y1) = sqrt(sum((YC - JMY1).^2) / JMM);
    end
end

%% 校准矩阵，把矩阵中的空值全部转换为0.00001，防止在计算中出错

OK = 3;

JMR2(isnan(JMR2)) = 0.00001;
JMSE(isnan(JMSE)) = 0.00001;
JMX1(JMX1 == 0) = 0.0001;
JMX2(JMX2 == 0) = 0.0001;
JMX0(JMX0 == 0) = 0.0001;
JMRMSE(isnan(JMRMSE)) = 0.00001; % 新增：对建模集RMSE矩阵的空值处理

%% 开始进行两波段任意循环检验
for x1 = 1:BM1
    for y1 = 1:BM2

        x = B11(x1, :);
        y = B21(y1, :);

        tVI = (x-y)./(x+y);   % 新构建的植被指数（和建模保持一致）乘除法要加（.）加减法不需要（2）
        %x-y,  x.*y (x-y)./(x+y)
        YC = tVI.* JMX1(x1, y1) + JMX0(x1, y1); % 线性
        % YC=tVI.^2.*JMX2(x1,y1)+tVI.*JMX1(x1,y1)+JMX0(x1,y1); % 二项式
        JYY1s = [ones(JYM, 1), JYY1']; % 一比一检验时的线性
        [b, bint, r, rint, stats] = regress(YC', JYY1s);
        JYR2(x1, y1) = stats(1);
        JYRE(x1, y1) = r(1); % 检验RE
        SLOP(x1, y1) = b(2);
        CS(x1, y1) = b(1); % 检验方程常数项

        JYRE(x1, y1) = sqrt(sum(((YC - JYY1)./ JYY1).^2) / JYM);
        RMSE(x1, y1) = sqrt(sum((YC - JYY1).^2) / JYM); % JYM为检验样本数
        RRMSE(x1, y1) = RMSE(x1, y1) / (sum(JYY1) / JYM);
        JMSE(x1, y1) = RMSE(x1, y1) / sqrt(JYM);  % 建模SE                                        
        JYSLOP = abs(1 - SLOP);
        % 计算检验集的偏差
        JYBias(x1, y1) = mean(YC - JYY1);
        % 计算检验集的RMSE
        JYRRMSE(x1, y1) = RMSE(x1, y1);
    end
end


%% 校准矩阵，把矩阵中的空值全部转换为0.00001，防止在计算中出错

OK = 4;

JYR2(isnan(JMR2)) = 0.000002;
JYRE(isnan(JMSE)) = 0.000002;
SLOP(SLOP == 0) = 0.00002;
CS(CS == 0) = 0.00001;

%% 选择综合评定标准:(建模R2+检验R2)/2-RRMSE-JYSLOP  利用多个综合的指标建立模型，提高普适性

RESULT = JMR2; %
%RESULT=JMR2-RRMSE-1.*JYSLOP; %
%RESULT=JMR2-RRMSE;%
%RESULT=RRMSE%
%% 排列结果将前500的结果写入excel表

RESULT3 = RESULT(:);
RESULT3(isnan(RESULT3)) = 0.000002;
RESULT1 = RESULT3;
RESULT2 = sort(RESULT1, 'descend'); 
%% 作最优结果的图
%提取前百分之

aa = size(JMR2, 1)
bb = size(JMR2, 2)
TUxmin = Wxmin;
TUxmax = TUxmin + (aa - 1) * Wdx;
TUymin = Wymin;
TUymax = TUymin + (bb - 1) * Wdy;

rrr1 = RESULT; 
rrr2 = tril(rrr1, 0); % 提取对角线下半部分的图，三种图选一种
%rrr2=triu(rrr1,0); % 提取对角线上半部分的图
%rrr2=rrr1;%% 提取全部的图
brr = find(rrr2 == 0);

rr1 = rrr1(:);
rr2 = sort(rr1, 'descend'); 
KK = K / 500;
rr2a = size(rr2, 1);
k1 = KK * rr2a;
k = round(k1);
TTT = rr2(k, 1);
rrr2(rrr2 <= 0) = [nan]; % 将小于0的变为空
rrr = rrr2;
plot_TU = rrr';
figure(1)
contourf(TUxmin:Wdx:TUxmax, TUymin:Wdy:TUymax, plot_TU, '.');
set(gca, 'xtick', [400:100:1000], 'ytick', [400:100:1000]); % [起始，间隔，结束]坐标
%clabel(C,h);% 线上的数值
colorbar
caxis([0, 0.7]); % R方柱坐标范围

title('DSI', 'Position', [700, 1000]); % title位置
colormap('jet'); % 将颜色设置为蓝色到红色

hold on
pcolor(TUxmin:Wdx:TUxmax, TUymin:Wdy:TUymax, plot_TU);
title('NDSI') % 图的标题，需要修改
xlabel('λ1 (nm)', 'FontName', 'Times New Roman', 'FontSize', 14, 'FontWeight', 'Bold');
ylabel('λ2 (nm)', 'FontName', 'Times New Roman', 'FontSize', 14, 'FontWeight', 'Bold');
shading interp % 对图像阴影处理
grid off
h = gca;
set(h, 'FontName', 'Times New Roman', 'FontSize', 14, 'FontWeight', 'Bold');
%%
R = zeros(500, 14); % 线性，增加两列用于存储RMSE
% R = zeros(500, 11);% 二项式
for o = 1:500;

    MAXresult = RESULT2(o, :);
    for i = 1:AM1;
        for j = 1:AM2;
            if RESULT(i, j) == RESULT2(o, :);
                v = [i j];
            end
        end
    end

    x = v(1);
    y = v(2);
    R(o, 1) = (x - 1) * Wdx + Wxmin;
    R(o, 2) = (y - 1) * Wdy + Wymin;
    R(o, 3) = JMR2(x, y);
    R(o, 4) = JMRMSE(x, y); % 建模集RMSE
    R(o, 5) = JYM; % 检验样本数（新增保留字段，若不需要可删除）
    R(o, 6) = JYR2(x, y);
    R(o, 7) = JYRRMSE(x, y); % 检验集RMSE
    R(o, 8) = JYRE(x, y); %
    R(o, 9) = RRMSE(x, y);
    R(o, 10) = SLOP(x, y);
    R(o, 11) = JMX0(x, y);
    R(o, 12) = JMX1(x, y);
    R(o, 13) = JMBias(x, y); % 建模集偏差
    R(o, 14) = JYBias(x, y); % 检验集偏差
end

OK = 5
%%
R1 = cell(500, 15);
R1(1, :) = {'λ1', 'λ2', '建模R2', '建模RMSE', '检验样本数', '检验R2', '检验RMSE', 'RE', 'RRMSE', '检验斜率', '评判标准', '建模方程', '检验方程', '建模Bias', '检验Bias'};
%% 展示结果

R1 = cell(500, 15);
R1(1, :) = {'λ1', 'λ2', '建模R2', '建模RMSE', '检验样本数', '检验R2', '检验RMSE', 'RE', 'RRMSE', '检验斜率', '评判标准', '建模方程', '检验方程', '建模Bias', '检验Bias'}; % 'Bias_train''RMSE_train''Bias''RMSE''RRMSE'

for o = 2:500;

    MAXresult = RESULT2(o, :);
    for i = 1:AM1;
        for j = 1:AM2;
            if RESULT(i, j) == RESULT2(o, :);
                v = [i j];
            end
        end
    end

    x=v(1);y=v(2);
R1(o,1)={(x-1)*Wdx+Wxmin};
R1(o,2)={(y-1)*Wdy+Wymin};
R1(o,3)={JMR2(x,y)};
R1(o,4)={JMRMSE(x,y)};
R1(o,5)={JYM};
R1(o,6)={JYR2(x,y)};
R1(o,7)={JYRRMSE(x,y)};
R1(o,8)={JYRE(x,y)};
R1(o,9)={RRMSE(x,y)};
R1(o,10)={SLOP(x,y)};
R1(o,11)={RESULT(x,y)};
R1(o,12)={['y='  num2str(JMX2(x,y)) 'x2' '+'  num2str(JMX1(x,y)) 'x' '+'  num2str(JMX0(x,y))]};
R1(o,13)={['y='  num2str(SLOP(x,y)) 'x' '+'  num2str(CS(x,y))]};
R1(o,14)={JMBias(x,y)};
R1(o,15)={JYBias(x,y)};
end
OK=6
disp(R1);
%% 输出结果
xlswrite('C:\Users\ABC\Desktop\GC\97\NDSI结果.xlsx',R1);