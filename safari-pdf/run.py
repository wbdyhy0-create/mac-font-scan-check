import time
from selenium import webdriver
from selenium.webdriver.common.by import By
d = webdriver.Safari()
try:
    d.get('http://127.0.0.1:8765/pdftest.html')
    text = ''
    for _ in range(200):
        el = d.find_element(By.ID, 'out')
        text = el.text
        if el.get_attribute('data-done'):
            break
        time.sleep(1)
    else:
        text = 'NO RESULT AFTER 200 s: ' + text
    print('== RESULT ==')
    print(text)
finally:
    d.quit()
