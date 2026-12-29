HTTPBinCallout callout = new HTTPBinCallout();

System.debug('=== 1. httpCalloutusingHTTPBinSuccess ===');
callout.httpCalloutusingHTTPBinSuccess();

System.debug('=== 2. httpCalloutusingHTTPBinMultiple ===');
callout.httpCalloutusingHTTPBinMultiple();

System.debug('=== 3. sendOrderData ===');
Map<String, Object> orderData = new Map<String, Object>{
    'orderId' => 'ORD-1001',
    'amount' => 250.00,
    'currency' => 'INR'
};
callout.sendOrderData('https://httpbin.org/status/500', JSON.serialize(orderData));
