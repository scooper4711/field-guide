-- Waits for the sourcebook check to finish: its spinner sits in the toolbar while it runs.
repeat 90 times
    if (count of (busy indicators of groups of toolbar 1 of window 1)) is 0 then exit repeat
    delay 1
end repeat
