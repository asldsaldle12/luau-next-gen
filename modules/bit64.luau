--!strict

local bit64 = {}

local MAX_SAFE_INT = 9007199254740991 -- 2^53 - 1
local TWO_32 = 4294967296 -- 2^32


local function bitreverse32(value: number): number
	local result = 0
	local val = math.floor(value)

	for i = 0, 31 do
		if bit32.band(val, bit32.lshift(1, i)) ~= 0 then
			result = bit32.bor(result, bit32.lshift(1, 31 - i))
		end
	end

	return result
end


local function popcount32(value: number): number
	local count = 0
	local val = math.floor(value)

	while val ~= 0 do
		count = count + 1
		val = bit32.band(val, val - 1) 
	end

	return count
end


local function split64(value: number): (number, number)
	local val = math.floor(math.abs(value))
	if val > MAX_SAFE_INT then
		val = MAX_SAFE_INT
	end

	local high = math.floor(val / TWO_32)
	local low = val % TWO_32

	return high, low
end

local function combine64(high: number, low: number): number
	return high * TWO_32 + low
end


local function to32bit(value: number): number
	return math.floor(math.abs(value)) % TWO_32
end


function bit64.band(a: number, b: number, ...): number
	local ah, al = split64(a)
	local bh, bl = split64(b)

	local resultH = bit32.band(ah, bh)
	local resultL = bit32.band(al, bl)

	local args = {...}
	for i = 1, #args do
		local ch, cl = split64(args[i])
		resultH = bit32.band(resultH, ch)
		resultL = bit32.band(resultL, cl)
	end

	return combine64(resultH, resultL)
end

function bit64.bor(a: number, b: number, ...): number
	local ah, al = split64(a)
	local bh, bl = split64(b)

	local resultH = bit32.bor(ah, bh)
	local resultL = bit32.bor(al, bl)

	local args = {...}
	for i = 1, #args do
		local ch, cl = split64(args[i])
		resultH = bit32.bor(resultH, ch)
		resultL = bit32.bor(resultL, cl)
	end

	return combine64(resultH, resultL)
end

function bit64.bxor(a: number, b: number, ...): number
	local ah, al = split64(a)
	local bh, bl = split64(b)

	local resultH = bit32.bxor(ah, bh)
	local resultL = bit32.bxor(al, bl)

	local args = {...}
	for i = 1, #args do
		local ch, cl = split64(args[i])
		resultH = bit32.bxor(resultH, ch)
		resultL = bit32.bxor(resultL, cl)
	end

	return combine64(resultH, resultL)
end

function bit64.bnot(a: number): number
	local ah, al = split64(a)
	local resultH = bit32.bnot(ah)
	local resultL = bit32.bnot(al)
	return combine64(resultH, resultL)
end

function bit64.lshift(a: number, disp: number): number
	local displacement = math.floor(disp)
	if displacement < 0 then
		return bit64.rshift(a, -displacement)
	end
	if displacement >= 64 then
		return 0
	end
	if displacement == 0 then
		return a
	end

	local ah, al = split64(a)

	if displacement >= 32 then

		return combine64(bit32.lshift(al, displacement - 32), 0)
	else

		local newHigh = bit32.bor(bit32.lshift(ah, displacement), bit32.rshift(al, 32 - displacement))
		local newLow = bit32.lshift(al, displacement)
		return combine64(newHigh, newLow)
	end
end

function bit64.rshift(a: number, disp: number): number
	local displacement = math.floor(disp)
	if displacement < 0 then
		return bit64.lshift(a, -displacement)
	end
	if displacement >= 64 then
		return 0
	end
	if displacement == 0 then
		return a
	end

	local ah, al = split64(a)

	if displacement >= 32 then

		return bit32.rshift(ah, displacement - 32)
	else

		local newHigh = bit32.rshift(ah, displacement)
		local newLow = bit32.bor(bit32.rshift(al, displacement), bit32.lshift(ah, 32 - displacement))
		return combine64(newHigh, newLow)
	end
end

function bit64.arshift(a: number, disp: number): number
	local displacement = math.floor(disp)
	if displacement < 0 then
		return bit64.lshift(a, -displacement)
	end
	if displacement >= 64 then
		return a < 0 and -1 or 0
	end
	if displacement == 0 then
		return a
	end

	local ah, al = split64(a)
	local signBit = bit32.band(ah, 0x80000000) ~= 0

	if displacement >= 32 then
		local result = bit32.arshift(ah, displacement - 32)
		return signBit and bit32.bor(result, bit32.lshift(0xFFFFFFFF, 32 - (displacement - 32))) or result
	else
		local newHigh = bit32.arshift(ah, displacement)
		local newLow = bit32.bor(bit32.rshift(al, displacement), bit32.lshift(ah, 32 - displacement))
		return combine64(newHigh, newLow)
	end
end


function bit64.lrotate(a: number, disp: number): number
	local displacement = math.floor(disp) % 64
	if displacement == 0 then
		return a
	end
	return bit64.bor(bit64.lshift(a, displacement), bit64.rshift(a, 64 - displacement))
end

function bit64.rrotate(a: number, disp: number): number
	local displacement = math.floor(disp) % 64
	if displacement == 0 then
		return a
	end
	return bit64.bor(bit64.rshift(a, displacement), bit64.lshift(a, 64 - displacement))
end


function bit64.extract(n: number, field: number, width: number?): number
	local w = width or 1
	if field < 0 or field >= 64 or w <= 0 or field + w > 64 then
		error("bit field out of range")
	end

	local shifted = bit64.rshift(n, field)
	local mask = bit64.lshift(1, w) - 1
	return bit64.band(shifted, mask)
end

function bit64.replace(n: number, v: number, field: number, width: number?): number
	local w = width or 1
	if field < 0 or field >= 64 or w <= 0 or field + w > 64 then
		error("bit field out of range")
	end

	local mask = bit64.lshift(1, w) - 1
	local clearMask = bit64.bnot(bit64.lshift(mask, field))
	local clearedValue = bit64.band(n, clearMask)
	local maskedNewValue = bit64.band(v, mask)
	local shiftedNewValue = bit64.lshift(maskedNewValue, field)

	return bit64.bor(clearedValue, shiftedNewValue)
end

function bit64.btest(a: number, b: number, ...): boolean
	return bit64.band(a, b, ...) ~= 0
end

function bit64.bset(a: number, bit: number): number
	if bit < 0 or bit >= 64 then
		error("bit position out of range")
	end
	return bit64.bor(a, bit64.lshift(1, bit))
end

function bit64.bclear(a: number, bit: number): number
	if bit < 0 or bit >= 64 then
		error("bit position out of range")
	end
	return bit64.band(a, bit64.bnot(bit64.lshift(1, bit)))
end

function bit64.btoggle(a: number, bit: number): number
	if bit < 0 or bit >= 64 then
		error("bit position out of range")
	end
	return bit64.bxor(a, bit64.lshift(1, bit))
end

function bit64.bget(a: number, bit: number): number
	if bit < 0 or bit >= 64 then
		error("bit position out of range")
	end
	return bit64.band(bit64.rshift(a, bit), 1)
end


function bit64.countlz(a: number): number
	if a == 0 then
		return 64
	end

	local ah, al = split64(a)

	if ah ~= 0 then
		return bit32.countlz(ah)
	else
		return 32 + bit32.countlz(al)
	end
end

function bit64.countrz(a: number): number
	if a == 0 then
		return 64
	end

	local ah, al = split64(a)

	if al ~= 0 then
		return bit32.countrz(al)
	else
		return 32 + bit32.countrz(ah)
	end
end

function bit64.popcount(a: number): number
	local ah, al = split64(a)
	return popcount32(ah) + popcount32(al)  
end


function bit64.ffs(a: number): number
	if a == 0 then
		return 0
	end
	return bit64.countrz(a) + 1
end

function bit64.fls(a: number): number
	if a == 0 then
		return 0
	end
	return 64 - bit64.countlz(a)
end

function bit64.ffz(a: number): number
	return bit64.ffs(bit64.bnot(a))
end

function bit64.flz(a: number): number
	return bit64.fls(bit64.bnot(a))
end

function bit64.bitreverse(a: number): number
	local ah, al = split64(a)
	local reversedHigh = bitreverse32(al)  
	local reversedLow = bitreverse32(ah)   
	return combine64(reversedHigh, reversedLow)
end

function bit64.byteswap(a: number): number
	local ah, al = split64(a)
	local swappedHigh = bit32.byteswap(al)
	local swappedLow = bit32.byteswap(ah)
	return combine64(swappedHigh, swappedLow)
end

function bit64.nibbleswap(a: number): number
	local ah, al = split64(a)

	local function swapNibbles(val: number): number
		local result = 0
		for i = 0, 3 do
			local byte = bit32.extract(val, i * 8, 8)
			local swapped = bit32.bor(bit32.lshift(bit32.band(byte, 0x0F), 4), bit32.rshift(byte, 4))
			result = bit32.bor(result, bit32.lshift(swapped, i * 8))
		end
		return result
	end

	return combine64(swapNibbles(ah), swapNibbles(al))
end


function bit64.parity(a: number): number
	return bit64.popcount(a) % 2
end

function bit64.evenparity(a: number): boolean
	return bit64.parity(a) == 0
end

function bit64.oddparity(a: number): boolean
	return bit64.parity(a) == 1
end

function bit64.togray(a: number): number
	return bit64.bxor(a, bit64.rshift(a, 1))
end

function bit64.fromgray(a: number): number
	local result = a
	local shift = 1

	while shift < 64 do
		result = bit64.bxor(result, bit64.rshift(a, shift))
		shift = shift * 2
	end

	return result
end

function bit64.ispow2(a: number): boolean
	return a > 0 and bit64.band(a, a - 1) == 0
end

function bit64.nextpow2(a: number): number
	if a <= 1 then
		return 1
	end

	local value = a - 1
	value = bit64.bor(value, bit64.rshift(value, 1))
	value = bit64.bor(value, bit64.rshift(value, 2))
	value = bit64.bor(value, bit64.rshift(value, 4))
	value = bit64.bor(value, bit64.rshift(value, 8))
	value = bit64.bor(value, bit64.rshift(value, 16))
	value = bit64.bor(value, bit64.rshift(value, 32))

	return value + 1
end


function bit64.tohex(a: number, n: number?): string
	local digits = n or 16
	if digits <= 0 or digits > 16 then
		digits = 16
	end

	local ah, al = split64(a)

	if digits <= 8 then
		return string.format("%0" .. digits .. "X", al)
	else
		local highDigits = digits - 8
		return string.format("%0" .. highDigits .. "X%08X", ah, al)
	end
end

function bit64.tobin(a: number, n: number?): string
	local digits = n or 64
	if digits <= 0 or digits > 64 then
		digits = 64
	end

	local result = ""
	for i = digits - 1, 0, -1 do
		result = result .. (bit64.bget(a, i) == 1 and "1" or "0")
	end

	return result
end

function bit64.fromhex(hex: string): number
	local num = tonumber(hex, 16)
	return num or 0
end

function bit64.frombin(bin: string): number
	local num = tonumber(bin, 2)
	return num or 0
end


function bit64.mask(width: number, offset: number?): number
	local off = offset or 0
	if width <= 0 or width > 64 or off < 0 or off + width > 64 then
		error("invalid mask parameters")
	end

	local mask = bit64.lshift(1, width) - 1
	return bit64.lshift(mask, off)
end


function bit64.clamp(value: number, min: number, max: number): number
	if value < min then return min end
	if value > max then return max end
	return value
end

function bit64.abs(a: number): number
	return math.abs(a)
end

function bit64.sign(a: number): number
	if a > 0 then return 1 end
	if a < 0 then return -1 end
	return 0
end


function bit64.hammingdistance(a: number, b: number): number
	return bit64.popcount(bit64.bxor(a, b))
end


function bit64.setbits(a: number, bits: {number}): number
	local result = a
	for _, bit in ipairs(bits) do
		result = bit64.bset(result, bit)
	end
	return result
end

function bit64.clearbits(a: number, bits: {number}): number
	local result = a
	for _, bit in ipairs(bits) do
		result = bit64.bclear(result, bit)
	end
	return result
end

function bit64.getbits(a: number): {number}
	local bits = {}

	for i = 0, 63 do
		if bit64.bget(a, i) == 1 then
			table.insert(bits, i)
		end
	end

	return bits
end

function bit64.checksum_xor(values: {number}): number
	local result = 0
	for _, value in ipairs(values) do
		result = bit64.bxor(result, value)
	end
	return result
end

return bit64
