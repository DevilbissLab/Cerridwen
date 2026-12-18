function [P,F] =  NSB_SpectralTools(P,F,options)
arguments
    P {mustBeNumeric}
    F (1,:) {mustBeNumeric}
    options.OpDim (1,1) {mustBeNumeric} = 2
    options.TrimSpectra logical = false
    options.TrimHzCutoff (1,1) {mustBeNumeric} = 50
    options.Transpose logical = false

    options.NormMethod (1,1) string = ""
    options.NormMethodOpt = []
    options.CenterMethod (1,1) string = ""
    options.ScaleMethod (1,1) string = ""

    options.SmoothingWindow (1,1) {mustBeNumeric} = 0
    options.SmoothingMethod (1,1) string = "mean"
    %options.doNormalization logical = false

end
%Spectrum Rows = time; Cols = Hz
%P = PowerSpectra
%F = Frequencies

if options.TrimSpectra
    %clean up PSD
    %Remove DC component
    F(1) = [];
    P(:,1) = [];

    %truncate spectra (to 50 Hz)
    P = P(:, 1:find(F <= options.TrimHzCutoff,1, 'last') );
    F = F(1:find(F <= options.TrimHzCutoff,1, 'last'));
end

if options.NormMethod ~= ""
    switch lower(options.NormMethod)
        case {"l1","relative"}
            %relative power (power/total power)
            SpectralNorm = sum(P,2,'omitnan'); %get sum for each row (i.e. each time slice)
            P = bsxfun(@rdivide, P, SpectralNorm);
        case "l2"
            %relative global power (power/total power)
            SpectralNorm = norm(P);
            P = bsxfun(@rdivide, P, SpectralNorm);
        case {"zscore","norm","range","medianiqr","scale","center"}
            P = normalize(P,options.OpDim, options.NormMethod, options.NormMethodOpt);
        case "scale+center"
            P = normalize(P,options.OpDim,"center",options.CenterMethod,"scale",options.ScaleMethod);
        case "default"
            P = normalize(P,options.OpDim,"center","median","scale","mad"); %R2018a
        case "trim"
            outliers = isoutlier(P,'percentiles',[0 99.9],options.OpDim);
            P(outliers)=0;
        case "compressor"
            outliers = isoutlier(P(:,F <= options.TrimHzCutoff),'percentiles',[0 options.NormMethodOpt],options.OpDim);
            if nnz(outliers) >= 1
            P = rescale(P,0,1,"InputMax",min(P(outliers)));
            else
            P = rescale(P,0,1);
            end
            % tempP = P;
            % tempP(outliers)=0;
            % [P,C,S] = normalize(tempP, options.OpDim, "range", [0 1]);
            % P(outliers)=1;
        otherwise
            error('MATLAB:NSB_SpectralTools IncorrectNormMethod');
    end
end

% Performs prewhitening of the dataset X. Prewhitening concentrates the main
% variance in the data in a relatively small number of dimensions, and
% removes all first-order structure from the data. In other words, after
% the prewhitening, the covariance matrix of the data is the identity
% matrix. The function returns the subtracted data mean in mu_X, and the
% applied linear mapping in W.
%
% This file is part of the Matlab Toolbox for Dimensionality Reduction.
% The toolbox can be obtained from http://homepage.tudelft.nl/19j49
% You are free to use, change, or redistribute this code in any way you
% want for non-commercial purposes. However, it is appreciated if you
% maintain the name of the original author.
%
% (C) Laurens van der Maaten, Delft University of Technology
% % Compute and apply the ZCA mapping
% mu_X = mean(X, 1);
% X = bsxfun(@minus, X, mu_X);
% mappedX = X / sqrtm(cov(X));
% if nargout > 1
%     W = X \ mappedX;
% end

if options.SmoothingWindow ~= 0
    if rem(options.SmoothingWindow,2)==0
        options.SmoothingWindow=options.SmoothingWindow-1;
    end
    Startbin = ceil(options.SmoothingWindow/2);
    Bins = size(P,options.OpDim);
    if options.OpDim == 1
        for curBin=1:Bins
            ConvMat = convmtx(P(curBin,:),options.SmoothingWindow);
            switch lower(options.SmoothingMethod)
                case "mean"
                    smP(curBin,:) = mean(ConvMat(:, Startbin:end-Startbin+1),options.OpDim);
                case "median"
                    smP(curBin,:) = median(ConvMat(:, Startbin:end-Startbin+1),options.OpDim);
                case "nanmean"
                    smP(curBin,:) = mean(ConvMat(:, Startbin:end-Startbin+1),options.OpDim,"omitmissing");
                case "nanmedian"
                    smP(curBin,:) = median(ConvMat(:, Startbin:end-Startbin+1),options.OpDim,"omitmissing");
                otherwise
                    error('MATLAB:NSB_SpectralTools IncorrectSmoothingMethod');
            end
        end
        % Method 1 (3x faster unvalidated)
        %     b = ones(1,numSamplesInFilterWin)./numSamplesInFilterWin;
        %     a = 1;
        % for curHz = 1:size(P,1);
        %     smP(curHz,:) = filtfilt(b,a,P(curHz,:));
        % end
    elseif options.OpDim == 2
        for curBin=1:Bins
            ConvMat = convmtx(P(:,curBin),options.SmoothingWindow);
            switch lower(options.SmoothingMethod)
                case "mean"
                    smP(:,curBin) = mean(ConvMat(Startbin:end-Startbin+1,:),options.OpDim);
                case "median"
                    smP(:,curBin) = median(ConvMat(Startbin:end-Startbin+1,:),options.OpDim);
                otherwise
                    error('MATLAB:NSB_SpectralTools IncorrectSmoothingMethod');
            end
        end
    else
        error('MATLAB:NSB_SpectralTools IncorrectSmoothingMethod');
    end
    P = smP; clear smP;
end

if options.Transpose
    P = P';
end
end