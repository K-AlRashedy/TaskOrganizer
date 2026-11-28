from django.db.models.signals import post_delete, post_save, pre_save
from django.dispatch import receiver

from .models import Task, recalculate_project_progress


@receiver(pre_save, sender=Task)
def _remember_previous_project(sender, instance: Task, **kwargs):
    if instance.pk:
        old_project_id = (
            Task.objects.filter(pk=instance.pk)
            .values_list("project_id", flat=True)
            .first()
        )
        instance._old_project_id = old_project_id
    else:
        instance._old_project_id = None


@receiver(post_save, sender=Task)
def _recalc_on_task_save(sender, instance: Task, **kwargs):
    old_project_id = getattr(instance, "_old_project_id", None)
    if old_project_id and old_project_id != instance.project_id:
        recalculate_project_progress(old_project_id)
    recalculate_project_progress(instance.project_id)


@receiver(post_delete, sender=Task)
def _recalc_on_task_delete(sender, instance: Task, **kwargs):
    recalculate_project_progress(instance.project_id)
