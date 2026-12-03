local env, db = CPAPI.GetEnv(...)
---------------------------------------------------------------
local Ring = ConsolePortUtilityToggle; env.Frame = Ring;
---------------------------------------------------------------

function Ring:OnSizeChanged()
	local width, height = self:GetSize()
	if not CPAPI.IsModernVersion then self.BgRunes:SetSize(width * 0.8, height * 0.8) end
	self.StickySlice:UpdateSize(width, height)
end

-- Retain the current wedge for a small angular margin. Inside that margin
-- an explicit commit requires an unambiguous hardware direction.
function Ring:GetAim(x,y,len,size)
	if not size or size<1 or len<math.max(.18,self:GetValidThreshold()) then return end
	local index=self:GetIndexForPos(x,y,len,size)
	local previous=self:GetFocusIndex()
	if index and previous and previous<=size and previous~=index then
		local angle=db.Radial:GetNormalizedAngle(x,y)
		local distance=db.Radial:GetAngleDistance(angle,db.Radial:GetAngleForIndex(previous,size))
		if distance<=180/size+math.min(4,24/size) then return previous end
	end
	return index
end

function Ring:RefreshOpeningHighlight()
	local size = self:GetAttribute('size') or 0
	local state = db.Gamepad:GetState()
	local best
	if size > 0 and state and state.sticks and self.sticks then
		for id, name in db:For('Gamepad/Index/Stick/ID') do
			local stick = self.sticks[name] and state.sticks[id]
			if stick and stick.len > 0 and (not best or stick.len > best.len) then best = stick end
		end
	end
	local index=best and self:GetAim(best.x,best.y,best.len,size)
	if index then
		self.ActiveSlice:SetIndex(index, size)
		self:ReflectStickPosition(self.axisInversion * best.x, self.axisInversion * best.y, best.len, self:IsValidThreshold(best.len))
	else
		self.ActiveSlice:SetOpacity(0)
		self.Arrow:SetAlpha(0)
	end
end

function Ring:OnDisplay()
	self:OnStickyIndexChanged()
	self:RefreshOpeningHighlight()
end

function Ring:OnStickyIndexChanged()
	self.stickyIndex = self:GetCurrentMetadataValue(env.Attributes.Sticky)
	local enableStickySlice = self.stickySelect and self.stickyIndex;
	self.StickySlice:SetShown(enableStickySlice)
	if enableStickySlice then
		self.StickySlice:SetAlpha(1)
		self.StickySlice:SetIndex(self.stickyIndex, self:GetAttribute('size'))
	end
end

Ring:SetScript('OnSizeChanged', Ring.OnSizeChanged)
Ring:HookScript('OnShow', Ring.OnDisplay)
env:AddLoader(function(self)
	self.StickySlice:Hide()
	self:RegisterColorCallbacks()
	self:UpdateColorSettings()
	if CPAPI.IsModernVersion then
		self.BgRunes:Hide()
		self.PulseAnim:Stop()
		self.PulseRotateAnim:Stop()

	else
		self.BgRunes:SetAtlas('ChallengeMode-RuneBG')
	end
end)

---------------------------------------------------------------
-- Frontend
---------------------------------------------------------------
local Clamp = Clamp;

function Ring:OnInput(x, y, len)
	local size  = self:GetAttribute('size')
	local index = self:GetAim(x,y,len,size)
	local obj = self:SetFocusByIndex(index,index)
	local valid = index ~= nil
	local rot   = self:ReflectStickPosition(self.axisInversion * x, self.axisInversion * y, len, valid)
	self:SetAnimations(obj, rot, len)

	if self.stickyIndex then
		self.StickySlice:SetAlpha(Clamp(1 - len, 0, 1))
	end
end

function Ring:GetTooltipRemovePrompt()
	if self:GetAttribute(env.Attributes.RemoveBlocked) then return end;
	return env:GetTooltipPrompt(REMOVE, self:GetAttribute(env.Attributes.RemoveButton));
end

function Ring:GetTooltipUsePrompt()
	return env:GetTooltipPrompt(USE, self:GetValidAcceptButton());
end

function Ring:GetValidAcceptButton()
	return   self:GetAttribute(env.Attributes.TriggerButton)
	or ( not self:GetAttribute(env.Attributes.AcceptBlocked)
	     and self:GetAttribute(env.Attributes.AcceptButton) );
end

function Ring:ResetRingDisplay()
	self:DismissNestedPreview()
	self:SetFocusByIndex(nil)
	self.ReportData = nil
end

function Ring:DismissNestedPreview()
	local preview = env.NestedRing
	if preview and preview:IsShown() then preview:Hide() end
end

function Ring:OnSelection(running)
	if running then
		self.ReportData = {};
	else
		local selected = self.ReportData
		self.ReportData = nil;
		if selected and selected.ring then
			self:SetFocusByIndex(nil)
			db.Radial:ToggleFocusFrame(self, true)
			self:RefreshOpeningHighlight()
		end
		env:TriggerEvent('OnSelectionChanged', selected)
	end
end

function Ring:OnSelectionAttributeAdded(attribute, value)
	self.ReportData[attribute] = value;
end

---------------------------------------------------------------
-- Animations
---------------------------------------------------------------
function Ring:SetAnimations(obj, rot, len)
	if CPAPI.IsModernVersion then return end
	local pulse = Clamp(len, 0.05, 0.25)

	self.PulseAnim.PulseIn:SetFromAlpha(pulse / 2)
	self.PulseAnim.PulseIn:SetToAlpha(pulse)
	self.PulseAnim.PulseOut:SetToAlpha(pulse / 2)
	self.PulseAnim.PulseOut:SetFromAlpha(pulse)
end

Ring:HookScript('OnHide', function(self)
	self:DismissNestedPreview()
	self:SetAnimations(nil, 0, 0)
	self:SetSliceTextAlpha(1)
end)

---------------------------------------------------------------
-- Announcements
---------------------------------------------------------------
local Messages, MessageCount = {}, 0;

function Ring:AnnounceAddition(link, set, force)
	local slug = self:GetButtonSlugForSet(set or 'LeftButton')
	if MessageCount > 10 then
		wipe(Messages)
		MessageCount = 0;
	end
	local messageID = self:GetBindingSuffixForSet(set) .. link;
	local messageIsNew = not Messages[messageID];
	if force or messageIsNew then
		CPAPI.Log('%s was added to your utility ring. Use: %s', link, slug or NOT_BOUND)
		Messages[messageID] = true;
		if messageIsNew then
			MessageCount = MessageCount + 1;
		end
	end
end

function Ring:AnnounceRemoval(link, set)
	CPAPI.Log('%s was removed from your utility ring.', link)
	local messageID = self:GetBindingSuffixForSet(set) .. link;
	if Messages[messageID] then
		Messages[messageID] = nil;
		MessageCount = MessageCount - 1;
	end
end

---------------------------------------------------------------
-- Callbacks
---------------------------------------------------------------
env:RegisterCallback('OnButtonFocus', function(self, button, focused)
	if not button:IsOwned(self) then return end;
	if focused then
		if button:IsCustomType() then
			self:SetSliceTextAlpha(0)
		else
			self:SetActiveSliceText(button:GetActiveText())
		end
	else
		self:SetActiveSliceText(nil)
		self:SetSliceTextAlpha(1)
	end
end, Ring)

env:RegisterCallback('OnButtonUpdated', function(self, button)
	if not button:IsOwned(self) then return end;
	self:SetSliceText(button:GetID(), button:GetActiveText())
end, Ring)