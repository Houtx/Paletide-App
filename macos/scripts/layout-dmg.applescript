on run argv
  if (count of argv) is not 1 then error "Expected the mounted volume name."
  set volumeName to item 1 of argv

  with timeout of 30 seconds
    tell application "Finder"
      repeat 40 times
        if exists disk volumeName then exit repeat
        delay 0.25
      end repeat
      if not (exists disk volumeName) then error "Finder did not register the mounted volume."

      tell disk volumeName
        open
        set installerWindow to container window
        set current view of installerWindow to icon view
        set toolbar visible of installerWindow to false
        set statusbar visible of installerWindow to false
        set pathbar visible of installerWindow to false
        set bounds of installerWindow to {160, 120, 880, 650}

        set viewOptions to icon view options of installerWindow
        set arrangement of viewOptions to not arranged
        set icon size of viewOptions to 112
        set text size of viewOptions to 14
        set label position of viewOptions to bottom
        set background picture of viewOptions to file ".background:dmg-background.png"

        set position of item "Paletide.app" to {175, 235}
        set position of item "应用程序" to {545, 235}
        set position of item "使用说明与许可" to {600, 380}

        update without registering applications
        delay 2
        close installerWindow
        delay 1
      end tell
    end tell
  end timeout
end run
