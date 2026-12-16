from django.contrib import admin
from .models import Pack, Question
class QuestionInline(admin.TabularInline):
    model = Question
    extra = 0
@admin.register(Pack)
class PackAdmin(admin.ModelAdmin):
    inlines = [QuestionInline]
@admin.register(Question)
class QuestionAdmin(admin.ModelAdmin):
    list_display = ('text', 'pack', 'position')
    list_filter = ('pack',)
