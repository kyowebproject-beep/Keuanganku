# Jalankan setelah "flutter create": memasang PIN, biometrik, dan widget.
import os, re, shutil

main = 'android/app/src/main/'

def put(source, target):
    os.makedirs(os.path.dirname(main + target), exist_ok=True)
    shutil.copy('ci/android/' + source, main + target)

put('MainActivity.kt', 'kotlin/com/kyoweb/keuanganku/MainActivity.kt')
put('BalanceWidget.kt', 'kotlin/com/kyoweb/keuanganku/BalanceWidget.kt')
put('balance_widget.xml', 'res/layout/balance_widget.xml')
put('balance_widget_info.xml', 'res/xml/balance_widget_info.xml')

path = main + 'AndroidManifest.xml'
text = open(path).read()
if 'BalanceWidget' not in text:
    permission = '<uses-permission android:name="android.permission.USE_BIOMETRIC"/>\n    <application'
    receiver = '''    <receiver android:name=".BalanceWidget" android:exported="false">
            <intent-filter><action android:name="android.appwidget.action.APPWIDGET_UPDATE"/></intent-filter>
            <meta-data android:name="android.appwidget.provider" android:resource="@xml/balance_widget_info"/>
        </receiver>
    </application>'''
    text = text.replace('<application', permission, 1).replace('</application>', receiver)
    text = re.sub(r'android:label="[^"]*"', 'android:label="Keuanganku"', text, count=1)
    open(path, 'w').write(text)
