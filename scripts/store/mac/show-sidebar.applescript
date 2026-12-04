-- The categories beside the list; the app remembers whether they were hidden.
if exists (first button of toolbar 1 of window 1 whose description is "Show Sidebar") then
    click (first button of toolbar 1 of window 1 whose description is "Show Sidebar")
end if
