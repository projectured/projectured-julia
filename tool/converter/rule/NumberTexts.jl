"""
    NumberTexts

A number as a text with a fixed count of decimals, as `@sprintf` writes it, because the library of Leia has no such function. The replacements of
[ApplicationReplacements.leia](ApplicationReplacements.leia) use it for the numbers of the frame statistics.
"""
module NumberTexts

export format_decimals

"""
The text of `value` with `decimals` decimals, up to 2, as `@sprintf("%.2f", value)` writes it for 2. A number has the exact value `fraction * 2^power`, so
whole numbers compute the last digit, and a value in the middle of two texts gets the even digit. A size of 2^52 or more is an error, because no measurement
of the editor has it.
"""
function format_decimals(value::Float64, decimals::Int)
    isnan(value) && return "NaN"
    0 <= decimals <= 2 && abs(value) < 4503599627370496.0 || error("format_decimals: no text for ", value, " with ", decimals, " decimals")
    bits = reinterpret(UInt64, value)
    code = Int((bits >> 52) & UInt64(2047))
    fraction = Int(bits & UInt64(4503599627370495)) + (code == 0 ? 0 : 4503599627370496)
    shift = 1075 - max(code, 1)                        # the size of the value is fraction / 2^shift, and shift is 1 or more
    scale = decimals == 0 ? 1 : decimals == 1 ? 10 : 100
    product = fraction * scale                         # less than 2^60
    units = 0
    if shift <= 60
        whole = 1 << shift
        units = div(product, whole)
        rest = 2 * (product - units * whole)
        (rest > whole || rest == whole && isodd(units)) && (units += 1)
    end
    sign = bits >> 63 == UInt64(1) ? "-" : ""
    decimals == 0 && return string(sign, units)
    return string(sign, div(units, scale), ".", lpad(string(units % scale), decimals, '0'))
end

end
