const express = require('express');
const router = express.Router();
const { authenticate, authorize } = require('../middlewares/auth');

const authCtrl = require('../controllers/authController');
const tripCtrl = require('../controllers/tripController');
const bookingCtrl = require('../controllers/bookingController');
const opCtrl = require('../controllers/operationController');

// 1-2. Auth
router.post('/auth/register', authCtrl.register);
router.post('/auth/login', authCtrl.login);

// 3-5. Tra cứu công khai
router.get('/stations', tripCtrl.getStations);
router.get('/trips/search', tripCtrl.searchTrips);
router.get('/trips/:id/seats', tripCtrl.getSeats);

// 6-8. Đặt vé & Đơn của tôi (A01, A03, A04)
router.post('/holds', authenticate, authorize('A03', 'A04'), bookingCtrl.createHold);
router.post('/holds/release-expired', authenticate, authorize('A01', 'A02', 'A03'), opCtrl.releaseExpiredHolds);
router.post('/payments', authenticate, authorize('A03', 'A04'), bookingCtrl.confirmPayment);
router.get('/orders/my', authenticate, authorize('A01', 'A03', 'A04'), bookingCtrl.getMyOrders);

// 9-11. Hậu mãi & Soát vé
router.post('/refunds', authenticate, authorize('A01', 'A03', 'A04'), opCtrl.refundTicket);
router.post('/exchanges', authenticate, authorize('A01', 'A03'), opCtrl.exchangeTicket);
router.post('/checkin', authenticate, authorize('A01', 'A03'), opCtrl.checkinTicket);

// 12-14. Ca bán vé (A01, A03)
router.get('/shifts', authenticate, authorize('A01', 'A03'), opCtrl.getShifts);
router.post('/shifts/open', authenticate, authorize('A01', 'A03'), opCtrl.openShift);
router.post('/shifts/close', authenticate, authorize('A01', 'A03'), opCtrl.closeShift);

// 15. Báo cáo (A01, A02)
router.get('/reports', authenticate, authorize('A01', 'A02'), opCtrl.getReports);

module.exports = router;
