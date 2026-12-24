# One name for every way of writing a Gmail address: Google ignores capitals, dots and what follows a plus. Null when it is not Gmail's.
def mailbox:
    (. // "") | ascii_downcase | gsub("^\\s+|\\s+$"; "")
    | if test("^[^@]+@(gmail|googlemail)\\.com$") then split("@")[0] | split("+")[0] | gsub("\\."; "") else "" end
    | if test("^[a-z0-9]+$") then . else null end;
