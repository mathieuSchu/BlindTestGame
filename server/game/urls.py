from django.urls import path
from . import views
urlpatterns = [path('', views.index), path('master/', views.master), path('play/', views.play), path('test/', views.test_mode), path('api/create/', views.create), path('api/join/', views.join), path('api/state/', views.state), path('api/control/', views.control), path('api/answer/', views.answer), path('api/roulette/', views.roulette)]
