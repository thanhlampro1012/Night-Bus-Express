--!strict
-- src/client/HudLayout.luau
-- Bo cuc HUD thuan theo kich thuoc man hinh (moi nut topBar >= 44px)

export type Rect = { x: number, y: number, w: number, h: number }

export type Layout = {
	compact: boolean,
	topBar: Rect,
	topButtons: { Rect },
	banner: Rect,
	actionDock: Rect,
	shopModal: Rect,
	settingsModal: Rect,
	titleCard: Rect,
	minTap: number,
}

local HudLayout = {}

local MARGIN = 8
HudLayout.MIN_TAP = 44

local function rect(x: number, y: number, w: number, h: number): Rect
	return {
		x = math.floor(x + 0.5),
		y = math.floor(y + 0.5),
		w = math.floor(w + 0.5),
		h = math.floor(h + 0.5),
	}
end

local function centerModal(vw: number, vh: number, insetTop: number, maxW: number, maxH: number): Rect
	local minY = insetTop + 4
	local availH = math.max(180, vh - minY - 8)
	local w = math.min(vw - 16, maxW)
	local h = math.min(availH, maxH)
	local y = minY + math.floor((availH - h) / 2)
	return rect((vw - w) / 2, y, w, h)
end

function HudLayout.overlaps(a: Rect, b: Rect): boolean
	return a.x < b.x + b.w and a.x + a.w > b.x and a.y < b.y + b.h and a.y + a.h > b.y
end

function HudLayout.compute(vw: number, vh: number, _touch: boolean, insetTop: number): Layout
	local compact = vw < 520
	local topY = insetTop + 6
	local barW = math.min(vw - MARGIN * 2, 490)
	local barH = 86
	local topBar = rect((vw - barW) / 2, topY, barW, barH)

	local topButtons: { Rect } = {
		rect(barW - 102, 4, 44, HudLayout.MIN_TAP),
		rect(barW - 52, 4, 44, HudLayout.MIN_TAP),
	}

	local bannerY = topY + barH + 6
	local bannerW = math.min(vw - MARGIN * 2, 490)
	local banner = rect((vw - bannerW) / 2, bannerY, bannerW, 38)

	local dockW = math.min(vw - MARGIN * 2, 560)
	local dockH = math.min(64, math.max(48, vh - (bannerY + 44) - MARGIN))
	local actionDock = rect((vw - dockW) / 2, vh - dockH - MARGIN, dockW, dockH)

	local shopModal = centerModal(vw, vh, insetTop, 454, 344)
	local settingsModal = centerModal(vw, vh, insetTop, 410, 326)
	local titleCard = centerModal(vw, vh, insetTop, 430, 250)

	return {
		compact = compact,
		topBar = topBar,
		topButtons = topButtons,
		banner = banner,
		actionDock = actionDock,
		shopModal = shopModal,
		settingsModal = settingsModal,
		titleCard = titleCard,
		minTap = HudLayout.MIN_TAP,
	}
end

return HudLayout
