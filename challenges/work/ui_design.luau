--!strict

-- Starts from m06-drone-wrench.
-- Learner file. UI design: three small functions a UI scripter keeps next to
-- a Figma file.
--   contrastRatio(a, b): the WCAG contrast ratio of two colours, each as
--   { r, g, b } with 0 to 255 per channel. It is always 1 or more.
--   toScale(px, framePx): a pixel size in a Figma frame as a UDim2 scale,
--   rounded to three decimals.
--   passes(ratio, textPx, bold): whether text of that pixel size meets WCAG.
--   Large text (24 px or more, or 18.66 px or more when bold) needs 3 to 1;
--   everything else needs 4.5 to 1.
-- Do not edit ui-design.luau.

local Design = {}

function Design.contrastRatio(a: { number }, b: { number }): number
	return 0
end

function Design.toScale(px: number, framePx: number): number
	return 0
end

function Design.passes(ratio: number, textPx: number, bold: boolean): boolean
	return false
end

return Design
