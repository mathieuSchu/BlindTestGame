from django.contrib.staticfiles.handlers import StaticFilesHandler
import os
from django.core.wsgi import get_wsgi_application
os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'config.settings')
application = StaticFilesHandler(get_wsgi_application())
