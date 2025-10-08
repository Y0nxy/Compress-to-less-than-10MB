# Compress-to-less-than-10MB
Adds a right-click for mp4 videos, instead of paying for discord nitro.
You will need ffmpeg for this.

# How?
1) open regedit and go to Computer\HKEY_CLASSES_ROOT\SystemFileAssociations\.mp4
2) go to shell, if you dont have shell make a new key named shell.
3) make a new key called Compress to under 10MB.
4) make a new key called command, in that key you will see (Default)
5) double click it and change the data to the path of your bat file and %1% (for ex. "C:\ffmpeg\compress10MB.bat" "%1")

# Enjoy!
