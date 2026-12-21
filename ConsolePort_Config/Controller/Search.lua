local env = CPAPI.GetEnv(...);
---------------------------------------------------------------
local Search = {}; env.Search = Search;
---------------------------------------------------------------

function Search:OnLoad()
	self.registry = env;
	self:SetScript('OnTextChanged', Search.OnTextChanged)
	self:SetScript('OnEnterPressed', Search.OnEnterPressed)
end

function Search:Validate(text)
	if not text then return nil end;
	text = text:trim()
	return text:len() >= MIN_CHARACTER_SEARCH and text or nil;
end

function Search:Debounce()
	self:Cancel()
	self.timer = C_Timer.NewTimer(0.5, function()
		self.timer = nil;
		local text = self:Validate(self:GetText())
		if text then
			self:OnDispatch(text)
		end
	end)
end

function Search:Cancel(dispatch)
 if self.timer then
  self.timer:Cancel()
  self.timer = nil
 end
 if dispatch and self.filterApplied then
  self:OnDispatch(nil)
 end
end

function Search:OnEnterPressed()
 local pending = self.timer
 self:ClearFocus()
 if pending and self.timer==pending then
  self:Cancel()
  local text = self:Validate(self:GetText())
  if text then self:OnDispatch(text) end
 end
end

function Search:OnTextChanged(userInput)
	SearchBoxTemplate_OnTextChanged(self)
	local text = self:Validate(self:GetText())
	if not userInput or not text then
		return self:Cancel(true)
	end
	self:Debounce()
end

function Search:OnDispatch(value)
	self.filterApplied = value and true or nil;
	self.registry:TriggerEvent('OnSearch', value)
end