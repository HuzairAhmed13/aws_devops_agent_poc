import time
def lambda_handler(event, context):
    print('CRITICAL: Calculation stuck in loop -- n')
    time.sleep(2)
    raise Exception('PaymentGatewayTimeout')
