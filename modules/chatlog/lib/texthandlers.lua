local texthandlers = {}
local ENDLINE = string.char(0x7F, 0x31)
local ITEM_MARK = string.char(0x1E)
local BM_MARK2 = string.char(0x1F)

texthandlers.HandleIncomingText = function(e)
	local redcol = e.mode%256
	
	if (redcol == 121 and gProfileSettings.mode.cancelmultimsg) then
		local a = string.find(e.message, 'Equipment changed', 1, true)

		if (a and not block_equip) then
			flip_block_equip:once(1)
			--ashita.tasks.once(1, flip_block_equip)
			block_equip = true
		elseif (a and block_equip) then
			e.blocked = true
			return
		end
	elseif (redcol == 123 and gProfileSettings.mode.cancelmultimsg) then
		local a = string.find(e.message, 'You were unable to change your equipped items', 1, true)
		local b = string.find(e.message, 'You cannot use that command while viewing the chat log', 1, true)
		local c = string.find(e.message, 'You must close the currently open window to use that command', 1, true)
		
		if ((a or b or c) and not block_cannot) then
			flip_block_cannot:once(1)
			--ashita.tasks.once(1, flip_block_cannot)
			block_cannot = true
		elseif ((a or b or c) and block_cannot) then
			e.blocked = true
			return
		end
	end
	
	if (block_modes:contains(e.mode)) then
		local endline = ENDLINE
		local item = ITEM_MARK
		if (not bm_message(e.message)) then
			if (e.message:endswith(endline)) then --allow add_to_chat messages with the modes we blocking
				e.blocked = true
				return
			end
		elseif (e.message:endswith(endline) and string.find(e.message, item, 1, true)) then --block items action messages
			e.blocked = true
			return
		end
	end

end

function bm_message(original)
    local check = ITEM_MARK
    local check2 = BM_MARK2
    if string.find(original, check, 1, true) or string.find(original, check2, 1, true) then
        return true
    end
end

function flip_block_equip()
	block_equip = not block_equip
end

function flip_block_cannot()
	block_cannot = not block_cannot
end

return texthandlers;