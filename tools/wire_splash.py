import io, os

base = '/downloads/moneyday_flutter/android/app/src/main/res'

def wr(path, text):
    io.open(path, 'w', encoding='utf-8').write(text)
    print(path)

# --- the launch window: black page, the mark alone, no navy square ---
launch = '''<?xml version="1.0" encoding="utf-8"?>
<!-- The launch screen: the app's own black, with the white M alone on it. The
     launcher icon is deliberately not used here, because its navy square has
     almost no separation from black and the mark ends up floating in nothing. -->
<layer-list xmlns:android="http://schemas.android.com/apk/res/android">
    <item android:drawable="@color/splash_background" />
    <item>
        <bitmap
            android:gravity="center"
            android:src="@drawable/splash_mark" />
    </item>
</layer-list>
'''
wr('%s/drawable/launch_background.xml' % base, launch)
wr('%s/drawable-v21/launch_background.xml' % base, launch)

# --- the colour both the splash and the first frame use ---
wr('%s/values/colors.xml' % base, '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <color name="ic_launcher_background">#0b1748</color>
    <!-- The page colour the app opens on, so the splash and the first frame are
         the same black and there is no colour jump at launch. -->
    <color name="splash_background">#000000</color>
</resources>
''')

# --- Android 12+: the platform splash, which masks the icon into a circle ---
v31 = '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- Android 12 and later draw the splash themselves: the icon inside a
         circle on the window background. The icon is the M on transparency,
         sized inside that circle's safe area, and the background is the same
         black the app opens on. -->
    <style name="LaunchTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowSplashScreenBackground">@color/splash_background</item>
        <item name="android:windowSplashScreenAnimatedIcon">@drawable/splash_mark</item>
        <item name="android:postSplashScreenTheme">@style/NormalTheme</item>
        <item name="android:windowBackground">@drawable/launch_background</item>
    </style>
    <style name="NormalTheme" parent="@android:style/Theme.Light.NoTitleBar">
        <item name="android:windowBackground">@color/splash_background</item>
    </style>
</resources>
'''
v31_night = v31.replace('Theme.Light.NoTitleBar', 'Theme.Black.NoTitleBar')
os.makedirs('%s/values-v31' % base, exist_ok=True)
os.makedirs('%s/values-night-v31' % base, exist_ok=True)
wr('%s/values-v31/styles.xml' % base, v31)
wr('%s/values-night-v31/styles.xml' % base, v31_night)

# --- pre-12 themes: the window behind the first frame is the same black ---
for folder, parent in (('values', 'Theme.Light.NoTitleBar'), ('values-night', 'Theme.Black.NoTitleBar')):
    wr('%s/%s/styles.xml' % (base, folder), '''<?xml version="1.0" encoding="utf-8"?>
<resources>
    <!-- Before Android 12 the launch background drawable does the work: black
         page, the M alone, no launcher icon. -->
    <style name="LaunchTheme" parent="@android:style/%s">
        <item name="android:windowBackground">@drawable/launch_background</item>
    </style>
    <!-- The window behind the Flutter UI: the app's own black, so the first
         frame does not flash a different colour. -->
    <style name="NormalTheme" parent="@android:style/%s">
        <item name="android:windowBackground">@color/splash_background</item>
    </style>
</resources>
''' % (parent, parent))
