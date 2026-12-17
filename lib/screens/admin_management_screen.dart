import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../core/app_colors.dart';
import '../models/product.dart';
import '../models/refill_order.dart';
import '../widgets/admin_order_status.dart';
import 'order_details_screen.dart';
import '../services/admin_repository.dart';
import '../widgets/logout_flow.dart';

class AdminManagementScreen extends StatefulWidget {
  const AdminManagementScreen({super.key});
  @override
  State<AdminManagementScreen> createState() => _AdminManagementScreenState();
}

class _AdminManagementScreenState extends State<AdminManagementScreen> {
  final _repo = AdminRepository();
  int _page = 0;
  static const _labels = ['Dashboard','Shop Management','Customer Management','Product Management','Order Management','Delivery Management','Reusable Containers','Reports & Analytics'];
  static const _icons = [Icons.dashboard_outlined,Icons.storefront_outlined,Icons.people_outline,Icons.inventory_2_outlined,Icons.receipt_long_outlined,Icons.local_shipping_outlined,Icons.recycling_outlined,Icons.analytics_outlined];

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: rrCanvas,
    appBar: AppBar(title: Text(_labels[_page]), actions: [IconButton(tooltip:'Log out',onPressed:()=>showLogoutFlow(context, admin: true),icon:const Icon(Icons.logout))]),
    drawer: NavigationDrawer(selectedIndex:_page,onDestinationSelected:(i){setState(()=>_page=i);Navigator.pop(context);},children:[const Padding(padding:EdgeInsets.fromLTRB(24,20,12,12),child:Text('REFILLRONDA ADMIN',style:TextStyle(fontWeight:FontWeight.w800,color:rrGreen))),for(var i=0;i<_labels.length;i++) NavigationDrawerDestination(icon:Icon(_icons[i]),label:Text(_labels[i]))]),
    body: switch(_page){0=>_dashboard(),1=>_shop(),2=>_customers(),3=>_products(),4=>_orders(false),5=>_orders(true),6=>_containers(),_=>_reports()},
  );

  Widget _dashboard()=>ListView(padding:const EdgeInsets.all(18),children:[
    const Text('Admin workspace',style:TextStyle(fontSize:24,fontWeight:FontWeight.w800,color:rrInk)),
    for(var i=1;i<_labels.length;i++) Card(child:ListTile(leading:Icon(_icons[i],color:rrGreen),title:Text(_labels[i]),trailing:const Icon(Icons.chevron_right),onTap:()=>setState(()=>_page=i))),
  ]);

  Widget _shop()=>StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(stream:_repo.watchShop(),builder:(c,s){final d=s.data?.data()??{};return ListView(padding:const EdgeInsets.all(18),children:[_fieldTile('Shop name',d['name']??'RefillRonda',()=>_editShop(d)),_fieldTile('Address',d['address']??'Set shop address',()=>_editShop(d)),_fieldTile('Contact number',d['phone']??'Set contact number',()=>_editShop(d)),_fieldTile('Delivery fee',d['deliveryFee']?.toString()??'0',()=>_editShop(d)),SwitchListTile(title:const Text('Shop accepting orders'),value:d['isOpen'] as bool? ?? true,onChanged:(v)=>_repo.saveShop({'isOpen':v}))]);});

  Widget _customers()=>_records(_repo.watchCustomers(),(d,ref)=>ListTile(leading:const Icon(Icons.person_outline),title:Text(d['displayName']??'Customer'),subtitle:Text('${d['email']??ref.id} · ${d['phoneNumber']??''}'),trailing:PopupMenuButton<String>(onSelected:(v)=>_repo.updateCustomer(ref.id,{'accountStatus':v}),itemBuilder:(_)=>const[PopupMenuItem(value:'Active',child:Text('Set active')),PopupMenuItem(value:'Disabled',child:Text('Disable account'))],child:Text(d['accountStatus']??'Active'))));

  Widget _products()=>ListView(padding:const EdgeInsets.all(16),children:[Align(alignment:Alignment.centerRight,child:FilledButton.icon(onPressed:()=>_editProduct(),icon:const Icon(Icons.add),label:const Text('Add product'))),...products.map((p)=>Card(child:ListTile(title:Text(p.name),subtitle:Text('${p.scent} · ${p.sizes.join('/')}\n${_lowStock(p.stock)?'(!) Low in stock':p.stock}'),isThreeLine:true,leading:_lowStock(p.stock)?_lowStockIcon():null,trailing:IconButton(onPressed:()=>_editProduct(id:p.id,data:{'name':p.name,'category':p.category,'scent':p.scent,'prices':p.prices,'description':p.description}),icon:const Icon(Icons.edit_outlined))))),_records(_repo.watchProducts(),(d,r){final stock=d['stock']??d['stockLabel']??'—';final low=_lowStock(stock);return Card(child:ListTile(title:Text(d['name']??r.id),subtitle:Text('${d['scent']??''} · Stock $stock${low?'\n(!) Low in stock':''}'),isThreeLine:low,leading:low?_lowStockIcon():null,trailing:IconButton(onPressed:()=>_editProduct(id:r.id,data:d),icon:const Icon(Icons.edit_outlined))));})]);

  bool _lowStock(Object? value) => value is num
      ? value <= 5
      : value?.toString().toLowerCase().contains('low') ?? false;

  Widget _lowStockIcon() => const CircleAvatar(
    radius: 18,
    backgroundColor: Color(0xFFFFEBEE),
    child: Icon(Icons.error_outline, color: Colors.red, size: 20),
  );

  Widget _orders(bool delivery) => _records(_repo.watchOrders(), (d, ref) {
    final order = RefillOrder.fromMap(ref.id, d, reference: ref);
    if (delivery && !order.method.toLowerCase().contains('deliver')) {
      return const SizedBox.shrink();
    }
    return Card(
      child: ListTile(
        onTap: () => openOrderDetails(context, order, admin: true),
        title: Text('Order ${order.id} · ${d['customerName'] ?? ref.parent.parent?.id ?? 'Customer'}'),
        subtitle: Text('${order.method} · ${order.status} · ${d['address'] ?? 'Pickup'} · ₱${d['subtotal'] ?? 0}'),
        trailing: IconButton(
          tooltip: 'Update status',
          icon: const Icon(Icons.edit_outlined),
          onPressed: order.status == 'Cancelled' ? null : () =>
              showAdminOrderStatus(context, order, (next, reason) =>
                  _repo.updateOrder(ref, next, cancellationReason: reason)),
        ),
      ),
    );
  });

  Widget _containers()=>_records(_repo.watchContainers(),(d,ref)=>Card(child:ListTile(title:Text(d['productName']??'Reusable container'),subtitle:Text('${d['status']??'Borrowed'} · Due ${d['returnDue']??'—'} · ${ref.parent.parent?.id??''}'),trailing:PopupMenuButton<String>(onSelected:(v)=>_repo.updateContainer(ref,v),itemBuilder:(_)=>const[PopupMenuItem(value:'Borrowed',child:Text('Borrowed')),PopupMenuItem(value:'Returned',child:Text('Mark returned'))]))));

  Widget _reports()=>ListView(padding:const EdgeInsets.all(18),children:[const Text('Live Firebase totals',style:TextStyle(fontSize:20,fontWeight:FontWeight.w800)),_countCard('Customers',_repo.watchCustomers()),_countCard('Products',_repo.watchProducts()),_countCard('Orders',_repo.watchOrders()),_countCard('Reusable containers',_repo.watchContainers())]);

  Widget _countCard(String label,Stream<List<QueryDocumentSnapshot<Map<String,dynamic>>>> stream)=>StreamBuilder(stream:stream,builder:(c,s)=>Card(child:ListTile(title:Text(label),trailing:Text('${s.data?.length??0}',style:const TextStyle(fontSize:20,fontWeight:FontWeight.bold)))));
  Widget _records(Stream<List<QueryDocumentSnapshot<Map<String,dynamic>>>> stream,Widget Function(Map<String,dynamic>,DocumentReference<Map<String,dynamic>>) item)=>StreamBuilder(stream:stream,builder:(c,s){if(s.hasError)return Center(child:Text('Could not load records: ${s.error}'));if(!s.hasData)return const Center(child:CircularProgressIndicator());if(s.data!.isEmpty)return const Center(child:Text('No records yet'));return ListView(padding:const EdgeInsets.all(16),children:s.data!.map((d)=>item(d.data(),d.reference)).toList());});
  Widget _fieldTile(String label,String value,VoidCallback edit)=>Card(child:ListTile(title:Text(label),subtitle:Text(value),trailing:const Icon(Icons.edit),onTap:edit));

  Future<void> _editShop(Map<String,dynamic> data)async{final name=TextEditingController(text:'${data['name']??'RefillRonda'}');final address=TextEditingController(text:'${data['address']??''}');final phone=TextEditingController(text:'${data['phone']??''}');final fee=TextEditingController(text:'${data['deliveryFee']??0}');await showDialog(context:context,builder:(c)=>AlertDialog(title:const Text('Shop details'),content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[for(final x in [('Name',name),('Address',address),('Phone',phone),('Delivery fee',fee)])Padding(padding:const EdgeInsets.only(bottom:8),child:TextField(controller:x.$2,decoration:InputDecoration(labelText:x.$1)))])),actions:[TextButton.icon(onPressed:()=>Navigator.pop(c),icon: const Icon(Icons.close_rounded, size: 18), label:const Text('Cancel')),FilledButton.icon(onPressed:(){_repo.saveShop({'name':name.text,'address':address.text,'phone':phone.text,'deliveryFee':double.tryParse(fee.text)??0});Navigator.pop(c);},icon: const Icon(Icons.save_outlined, size: 18), label:const Text('Save'))]));}

  Future<void> _editProduct({String? id,Map<String,dynamic>? data})async{final name=TextEditingController(text:'${data?['name']??''}');final scent=TextEditingController(text:'${data?['scent']??''}');final stock=TextEditingController(text:'${data?['stock']??''}');final category=TextEditingController(text:'${data?['category']??'Home care'}');await showDialog(context:context,builder:(c)=>AlertDialog(title:Text(id==null?'Add product':'Edit product'),content:Column(mainAxisSize:MainAxisSize.min,children:[for(final x in [('Name',name),('Scent/variety',scent),('Category',category),('Stock',stock)])TextField(controller:x.$2,decoration:InputDecoration(labelText:x.$1))]),actions:[TextButton.icon(onPressed:()=>Navigator.pop(c),icon: const Icon(Icons.close_rounded, size: 18), label:const Text('Cancel')),FilledButton.icon(onPressed:(){_repo.saveProduct(id,{'name':name.text,'scent':scent.text,'category':category.text,'stock':int.tryParse(stock.text)??0,'prices':data?['prices']??[45,82,155],'isActive':true});Navigator.pop(c);},icon: const Icon(Icons.save_outlined, size: 18), label:const Text('Save'))]));}


}
