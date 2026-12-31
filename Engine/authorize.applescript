on run args
    set actionName to item 1 of args
    if actionName is "install" then
        set promptText to "Allow Site Hours to save the website schedule and update blocking for all users on this Mac?"
    else if actionName is "remove" then
        set promptText to "Remove the automatic website schedule and its rules? Your original permanent blocks will remain."
    else
        error "Unknown action."
    end if
    set cmd to "/bin/zsh -f -c " & quoted form of (item 2 of args) & " schedule " & quoted form of actionName
    repeat with i from 3 to (count args)
        set cmd to cmd & " " & quoted form of (item i of args)
    end repeat
    return do shell script cmd with administrator privileges with prompt promptText
end run
