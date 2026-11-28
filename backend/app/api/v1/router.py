from fastapi import APIRouter

from app.api.v1 import (
    attendance,
    audit_logs,
    auth,
    dashboard,
    fitness,
    gyms,
    health,
    lockers,
    member_portal,
    members,
    payments,
    plans,
    public,
    reminders,
    reports,
    store,
    trainers,
)

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(auth.router)
api_router.include_router(public.router)
api_router.include_router(dashboard.router)
api_router.include_router(gyms.router)
api_router.include_router(plans.router)
api_router.include_router(members.router)
api_router.include_router(payments.router)
api_router.include_router(lockers.router)
api_router.include_router(member_portal.router)
api_router.include_router(attendance.router)
api_router.include_router(reminders.router)
api_router.include_router(reports.router)
api_router.include_router(store.router)
api_router.include_router(trainers.router)
api_router.include_router(fitness.router)
api_router.include_router(audit_logs.router)
